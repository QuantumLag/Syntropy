import math

from app.services.firebase_service import get_db

CLUSTERS = ["WASH", "Health", "Protection", "Education", "Food Security", "Shelter", "Logistics"]
OUT_OF_REACH_KM = 200


def _to_float(value):
	try:
		return float(value)
	except (TypeError, ValueError):
		return None


def _cluster_specialty_match(cluster: str, specialty: str) -> bool:
	c = (cluster or "").strip().lower()
	s = (specialty or "").strip().lower()
	if not c or not s:
		return False

	aliases = {
		"wash": ["wash", "water", "sanitation", "hygiene"],
		"logistics": ["logistics", "supply", "driver", "driving", "transport"],
		"shelter": ["shelter", "construction", "engineer", "carpent"],
		"food security": ["food", "nutrition", "cook"],
		"health": ["health", "medicine", "medical", "doctor", "nurs", "paramedic", "first aid", "emergency"],
		"protection": ["protection", "safety", "security"],
		"education": ["education", "teach", "learning"],
	}
	tokens = aliases.get(c, [c])
	return any(token in s for token in tokens)


def _coords(entity: dict) -> tuple[float, float] | None:
	lat, lng = _to_float(entity.get("latitude")), _to_float(entity.get("longitude"))
	return None if lat is None or lng is None else (lat, lng)


def _haversine_km(lat1: float, lon1: float, lat2: float, lon2: float) -> float:
	earth_radius_km = 6371.0
	d_lat = math.radians(lat2 - lat1)
	d_lon = math.radians(lon2 - lon1)
	a = (
		math.sin(d_lat / 2) ** 2
		+ math.cos(math.radians(lat1))
		* math.cos(math.radians(lat2))
		* math.sin(d_lon / 2) ** 2
	)
	c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a))
	return earth_radius_km * c


def _load_volunteer_roster() -> list[dict]:
	return [{**(d.to_dict() or {}), "id": d.id} for d in get_db().collection("volunteers").stream()]


def get_strategic_matches(incident_id: str, incident: dict = None) -> dict:
	if incident is None:
		db = get_db()
		report_ref = db.collection("reports").document(incident_id)
		report_doc = report_ref.get()
		if not report_doc.exists:
			raise ValueError(f"Incident/report {incident_id} not found")
		incident = report_doc.to_dict() or {}
		
	incident["id"] = incident_id

	at = _coords(incident)
	volunteers = _load_volunteer_roster()
	incident_cluster = (incident.get("un_cluster") or "").strip()

	# Step 1: Cluster Filter & Workload Filter
	filtered = []
	volunteers = [v for v in volunteers if v.get("status") != "off_duty"]
	for v in volunteers:
		active = v.get("active_missions") or 0
		if active > 2:
			continue  # Skip overloaded volunteers
		if _cluster_specialty_match(incident_cluster, v.get("specialty", "")):
			filtered.append(v)
			
	if len(filtered) < 3:
		# Top up with any other volunteer under the workload limit so a full
		# 1 lead + 2 support team can be proposed.
		for v in volunteers:
			if v not in filtered and (v.get("active_missions") or 0) <= 2:
				v = {**v, "cross_cluster": True}
				filtered.append(v)

	# Step 2: Proximity Sort. A distance is only given when both positions are known.
	scored: list[dict] = []
	for volunteer in filtered:
		where = _coords(volunteer)
		distance_km = round(_haversine_km(*at, *where), 2) if at and where else None
		scored.append({**volunteer, "distance_km": distance_km})

	# Out-of-reach people last, then specialists first, nearest, and least busy.
	sorted_matches = sorted(
		scored,
		key=lambda x: (
			(x["distance_km"] or 0) > OUT_OF_REACH_KM,
			bool(x.get("cross_cluster")),
			x["distance_km"] is None,
			x["distance_km"] or 0,
			x.get("active_missions") or 0,
		),
	)

	# Step 3: Team Assignment Logic (1 Lead + 2 Support)
	top_matches = []
	lead_assigned = False
	
	for match in sorted_matches:
		if len(top_matches) >= 3:
			break
			
		exp = (match.get("experience_level") or "").lower()
		is_expert = "expert" in exp or "professional" in exp
		
		if not lead_assigned and is_expert:
			match["team_role"] = "Lead"
			lead_assigned = True
			top_matches.append(match)
		else:
			match["team_role"] = "Support"
			top_matches.append(match)
			
	# If no expert was found for Lead, make the first one Lead
	if top_matches and not lead_assigned:
		top_matches[0]["team_role"] = "Lead"

	return {
		"incident": incident,
		"matched_volunteers": top_matches,
	}
