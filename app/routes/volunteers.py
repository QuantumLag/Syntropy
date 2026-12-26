from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel

from app.services.auth import require_coordinator, require_self
from app.services.firebase_service import get_db, reset_demo_data
from app.services.matcher_service import _cluster_specialty_match, _haversine_km, _to_float

router = APIRouter(prefix="/volunteers", tags=["volunteers"])
admin_router = APIRouter(prefix="/admin", tags=["admin"], dependencies=[Depends(require_coordinator)])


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
    vols = [{**(d.to_dict() or {}), "id": d.id} for d in get_db().collection("volunteers").stream()]
    vols.sort(key=lambda v: v.get("name") or "")
    return vols


@router.get("/{volunteer_id}", dependencies=[Depends(require_self)])
def get_volunteer(volunteer_id: str):
    return _volunteer_or_404(volunteer_id)[1]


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


@admin_router.post("/reset-demo")
def reset_demo():
    """Restore the demo dataset (wipes reports, volunteers and vault metadata)."""
    return {"status": "reset", "counts": reset_demo_data()}
