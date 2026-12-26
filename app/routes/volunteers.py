import threading
import uuid
from datetime import datetime, timezone
from typing import Literal

from fastapi import APIRouter, Depends, File, HTTPException, Response, UploadFile
from fastapi.concurrency import run_in_threadpool
from pydantic import BaseModel, Field

from app.services import activity, geocode
from app.services import volunteer_accounts as accounts
from app.services.auth import require_coordinator, require_self
from app.services.firebase_service import get_db, pinned_workspace
from app.services.matcher_service import _cluster_specialty_match, _haversine_km, _to_float

router = APIRouter(prefix="/volunteers", tags=["volunteers"])
_coordinator = [Depends(require_coordinator)]
_accounts_lock = threading.Lock()  # usernames must stay unique


def _volunteer_or_404(volunteer_id: str) -> tuple:
    ref = get_db().collection("volunteers").document(volunteer_id)
    doc = ref.get()
    if not doc.exists:
        raise HTTPException(status_code=404, detail="Volunteer not found")
    return ref, {**(doc.to_dict() or {}), "id": volunteer_id}


def _all_reports() -> list[dict]:
    return [{**(d.to_dict() or {}), "id": d.id} for d in get_db().collection("reports").stream()]


def _distance(v: dict, r: dict) -> float | None:
    coords = [_to_float(x) for x in (v.get("latitude"), v.get("longitude"), r.get("latitude"), r.get("longitude"))]
    return None if None in coords else round(_haversine_km(*coords), 1)


@router.get("", dependencies=[Depends(require_coordinator)])
def list_volunteers():
    vols = _all_volunteers()
    if any(v.get("location_lookup") == "pending" for v in vols):
        geocode.resolve_pending()
    vols.sort(key=lambda v: (v.get("name") or "").lower())
    return [accounts.public(v) for v in vols]


class VolunteerFields(BaseModel):
    name: str = Field(min_length=1, max_length=120)
    phone: str = Field("", max_length=40)
    specialty: str = Field("", max_length=120)
    experience_level: Literal["Beginner", "Intermediate", "Expert"] = "Beginner"
    location: str = Field("", max_length=200)
    languages: list[str] = []
    available_assets: list[str] = []
    # Set only when someone picked the spot on the map.
    latitude: float | None = Field(None, ge=-90, le=90)
    longitude: float | None = Field(None, ge=-180, le=180)

    def record(self) -> dict:
        d = self.model_dump(exclude={"latitude", "longitude"})
        for k in ("name", "phone", "specialty", "location"):
            d[k] = " ".join(d[k].split())
        if not d["name"]:
            raise HTTPException(status_code=400, detail="Enter a name.")
        return d

    def position(self, area: str) -> dict:
        if self.latitude is not None and self.longitude is not None:
            return {"latitude": self.latitude, "longitude": self.longitude,
                    "location_source": "map", "location_match": None, "location_lookup": "done"}
        return geocode.location_fields(area)


def _all_volunteers() -> list[dict]:
    return [{**(d.to_dict() or {}), "id": d.id} for d in get_db().collection("volunteers").stream()]


def _today() -> str:
    return datetime.now(timezone.utc).date().isoformat()


@router.post("", dependencies=_coordinator)
def add_volunteer(body: VolunteerFields):
    """Creates an account. The password is only ever shown in this response."""
    with pinned_workspace():
        fields, password = body.record(), accounts.new_password()
        position = body.position(fields["location"])
        with _accounts_lock:
            username = accounts.make_username(fields["name"], accounts.taken_usernames(_all_volunteers()))
            v = {**accounts.new_record(fields, username, password), **position, "joined": _today()}
            vid = f"v-{uuid.uuid4().hex[:12]}"
            get_db().collection("volunteers").document(vid).set(v)
        activity.log("Added a volunteer", v["name"])
        return {"volunteer": accounts.public({**v, "id": vid}), "password": password}


@router.get("/import-template.csv", include_in_schema=False)
def import_template():
    return Response(accounts.TEMPLATE, media_type="text/csv",
                    headers={"Content-Disposition": 'attachment; filename="volunteers-template.csv"'})


def _import(data: bytes, filename: str) -> dict:
    people = accounts.parse_sheet(data, filename)
    added, skipped, notes = [], [], []
    with pinned_workspace(), _accounts_lock:
        existing = _all_volunteers()
        taken = accounts.taken_usernames(existing)
        phones = {accounts.phone_key(v.get("phone")) for v in existing} - {""}
        names = {(v.get("name") or "").lower() for v in existing if not accounts.phone_key(v.get("phone"))}
        for p in people:
            name, phone = p.get("name", "")[:120], accounts.phone_key(p.get("phone"))
            if not name:
                skipped.append(f"Row {p['row']}: no name")
                continue
            if phone in phones if phone else name.lower() in names:
                skipped.append(f"Row {p['row']}: {name} is already registered")
                continue
            phones.add(phone) if phone else names.add(name.lower())
            if not accounts.matches_a_need(p.get("specialty", "")):
                notes.append(f"{name}: skill \"{p.get('specialty', '')}\" doesn't match a type of need"
                             if p.get("specialty") else f"{name}: no skill given")
            username, password = accounts.make_username(name, taken), accounts.new_password()
            taken.add(username)
            v = {**accounts.new_record({**p, "name": name}, username, password), "joined": _today(),
                 "location_source": None, "location_lookup": "pending" if p.get("location") else "not_found"}
            get_db().collection("volunteers").document(f"v-{uuid.uuid4().hex[:12]}").set(v)
            added.append({"name": name, "phone": v["phone"], "username": username, "password": password})
        activity.log(f"Imported {len(added)} volunteers")
        geocode.resolve_pending()  # one lookup per second, so in the background
    return {"added": added, "skipped": skipped, "notes": notes}


@router.post("/import", dependencies=_coordinator)
async def import_volunteers(file: UploadFile = File(...)):
    data = await file.read()
    if len(data) > 5 * 1024 * 1024:
        raise HTTPException(status_code=413, detail="File too large (max 5 MB).")
    return await run_in_threadpool(_import, data, file.filename or "")


@router.put("/{volunteer_id}", dependencies=_coordinator)
def edit_volunteer(volunteer_id: str, body: VolunteerFields):
    with pinned_workspace():
        ref, old = _volunteer_or_404(volunteer_id)
        changes = body.record()
        if body.latitude is not None or changes["location"] != (old.get("location") or ""):
            changes.update(body.position(changes["location"]))
        ref.update(changes)
        activity.log("Edited a volunteer", changes["name"])
        return accounts.public({**old, **changes})


@router.post("/{volunteer_id}/password", dependencies=_coordinator)
def reset_password(volunteer_id: str):
    """New password; signs the volunteer out on every device."""
    ref, v = _volunteer_or_404(volunteer_id)
    password = accounts.new_password()
    ref.update({"password_hash": accounts.hash_password(password),
                "session_version": int(v.get("session_version") or 0) + 1})
    activity.log("Set a new password", v.get("name"))
    return {"username": v.get("username"), "password": password}


@router.delete("/{volunteer_id}", dependencies=_coordinator)
def remove_volunteer(volunteer_id: str):
    ref, v = _volunteer_or_404(volunteer_id)
    if any(volunteer_id in (r.get("deployed_team") or []) and r.get("status") == "deployed" for r in _all_reports()):
        raise HTTPException(status_code=409, detail=f"{v.get('name')} is on a mission. Resolve it first.")
    ref.delete()
    activity.log("Removed a volunteer", v.get("name"))
    return {"status": "removed"}


@router.get("/{volunteer_id}", dependencies=[Depends(require_self)])
def get_volunteer(volunteer_id: str):
    return accounts.public(_volunteer_or_404(volunteer_id)[1])


@router.get("/{volunteer_id}/missions", dependencies=[Depends(require_self)])
def volunteer_missions(volunteer_id: str):
    """Incidents this volunteer is (or was) deployed to, newest first."""
    _, vol = _volunteer_or_404(volunteer_id)
    missions = []
    for r in _all_reports():
        if volunteer_id not in (r.get("deployed_team") or []):
            continue
        # Notes and offers don't change where the volunteer is in the mission.
        mine = [u for u in r.get("mission_updates") or []
                if u.get("volunteer_id") == volunteer_id and u.get("status") in ("en_route", "on_site", "completed")]
        r["my_role"] = (r.get("deployed_roles") or {}).get(volunteer_id, "Support")
        r["my_status"] = mine[-1]["status"] if mine else "assigned"
        r["distance_km"] = _distance(vol, r)
        missions.append(r)
    # Active first, then most recent.
    active = sorted([m for m in missions if m.get("status") != "resolved"], key=lambda m: m.get("deployed_at") or "", reverse=True)
    past = sorted([m for m in missions if m.get("status") == "resolved"], key=lambda m: m.get("deployed_at") or "", reverse=True)
    return active + past


@router.get("/{volunteer_id}/nearby", dependencies=[Depends(require_self)])
def volunteer_nearby(volunteer_id: str, radius_km: float = 100):
    """Open incidents not yet staffed, nearest first, flagged when they match the volunteer's skills."""
    _, vol = _volunteer_or_404(volunteer_id)
    out = []
    for r in _all_reports():
        if r.get("status") != "pending_review":
            continue
        dist = _distance(vol, r)
        if dist is not None and dist > radius_km:
            continue
        r["distance_km"] = dist
        r["skill_match"] = _cluster_specialty_match(r.get("un_cluster") or "", vol.get("specialty") or "")
        r["i_offered"] = any(
            u.get("volunteer_id") == volunteer_id and u.get("status") == "offered"
            for u in r.get("mission_updates") or []
        )
        out.append(r)
    out.sort(key=lambda r: (not r["skill_match"], r["distance_km"] if r["distance_km"] is not None else 1e9))
    return out


class AvailabilityRequest(BaseModel):
    available: bool


@router.post("/{volunteer_id}/availability", dependencies=[Depends(require_self)])
def set_availability(volunteer_id: str, body: AvailabilityRequest):
    ref, _ = _volunteer_or_404(volunteer_id)
    status = "available" if body.available else "off_duty"
    ref.update({"status": status})
    return {"id": volunteer_id, "status": status}
