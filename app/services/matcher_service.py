import json
import math
import random
from pathlib import Path

from app.services.firebase_service import get_db

BANGALORE_LAT = 12.9716
BANGALORE_LNG = 77.5946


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
		"logistics": ["logistics", "supply", "driver", "transport"],
		"shelter": ["shelter", "construction", "engineer"],
		"food security": ["food", "nutrition"],
		"health": ["health", "medicine", "medical", "doctor", "nurse", "emergency"],
		"protection": ["protection", "safety", "security"],
		"education": ["education", "teacher", "learning"],
	}
	tokens = aliases.get(c, [c])
	return any(token in s for token in tokens)


def _generate_mock_coords(base_lat: float, base_lng: float, seed: str | None = None) -> tuple[float, float]:
	rng = random.Random(seed or "bangalore-default")
	# ~5-10km spread around the base coordinates.
	lat = base_lat + rng.uniform(-0.09, 0.09)
	lng = base_lng + rng.uniform(-0.09, 0.09)
	return lat, lng


def _ensure_coords(entity: dict, base_lat: float = BANGALORE_LAT, base_lng: float = BANGALORE_LNG, seed: str | None = None) -> tuple[float, float]:
	lat = _to_float(entity.get("latitude"))
	lng = _to_float(entity.get("longitude"))
	if lat is not None and lng is not None:
		return lat, lng
	return _generate_mock_coords(base_lat, base_lng, seed=seed)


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
	db = get_db()
	volunteers = []
	try:
		docs = db.collection("volunteers").stream()
		for doc in docs:
			volunteers.append({**(doc.to_dict() or {}), "id": doc.id})
	except Exception as e:
		print(f"Failed to load volunteers from Firestore: {e}")
	
	if not volunteers:
		# Fallback to local json
		project_root = Path(__file__).resolve().parents[2]
		roster_path = project_root / "reference_data" / "volunteer_roster.json"
		if roster_path.exists():
			with roster_path.open("r", encoding="utf-8") as fp:
				data = json.load(fp)
				volunteers = data if isinstance(data, list) else []
	return volunteers


def get_strategic_matches(incident_id: str, incident: dict = None) -> dict:
	if incident is None:
		db = get_db()
		report_ref = db.collection("reports").document(incident_id)
		report_doc = report_ref.get()
		if not report_doc.exists:
			raise ValueError(f"Incident/report {incident_id} not found")
		incident = report_doc.to_dict() or {}
		
	incident["id"] = incident_id

	had_coords = _to_float(incident.get("latitude")) is not None and _to_float(incident.get("longitude")) is not None
	incident_lat, incident_lng = _ensure_coords(incident, BANGALORE_LAT, BANGALORE_LNG, seed=f"incident-{incident_id}")
	incident["latitude"] = incident_lat
	incident["longitude"] = incident_lng

	# Backfill coordinates for future realtime stream consumption, skip for demo.
	if not had_coords and not incident_id.startswith("demo-"):
		db = get_db()
		report_ref = db.collection("reports").document(incident_id)
		report_ref.update({"latitude": incident_lat, "longitude": incident_lng})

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

	# Step 2: Proximity Sort
	scored: list[dict] = []
	for volunteer in filtered:
		name = volunteer.get("name", "volunteer")
		vlat, vlng = _ensure_coords(volunteer, incident_lat, incident_lng, seed=f"volunteer-{name}")
		distance_km = _haversine_km(incident_lat, incident_lng, vlat, vlng)
		scored.append(
			{
				**volunteer,
				"latitude": vlat,
				"longitude": vlng,
				"distance_km": round(distance_km, 2),
			}
		)

	# Specialists first, then nearest.
	sorted_matches = sorted(scored, key=lambda x: (bool(x.get("cross_cluster")), x["distance_km"]))
	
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
