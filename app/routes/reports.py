import logging
import threading
from datetime import datetime, timezone
from typing import Literal

from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel, Field

from app.services import activity, geocode, heuristics, organisation, reanalysis
from app.services import volunteer_accounts as accounts
from app.services.ai_services import generate_strategic_brief
from app.services.auth import Principal, current_user, require_coordinator, sign_file_url
from app.services.firebase_service import get_db
from app.services.ingest import client_time, valid_client_id
from app.services.matcher_service import CLUSTERS, _haversine_km, get_strategic_matches
from app.services.storage_service import StorageService

logger = logging.getLogger(__name__)

router = APIRouter(prefix="/reports", tags=["reports"], dependencies=[Depends(current_user)])
_coordinator = [Depends(require_coordinator)]
IMAGE_TYPES = (".jpg", ".jpeg", ".png", ".gif", ".bmp", ".webp")
_updates_lock = threading.Lock()  # mission updates are read-modify-write


def _doc_or_404(report_id: str):
    ref = get_db().collection("reports").document(report_id)
    doc = ref.get()
    if not doc.exists:
        raise HTTPException(status_code=404, detail=f"Report {report_id} not found")
    return ref, (doc.to_dict() or {})


@router.get("", dependencies=_coordinator)
def list_reports():
    """All reports, highest priority first."""
    reports = [{**(d.to_dict() or {}), "id": d.id} for d in get_db().collection("reports").stream()]
    if any(r.get("location_lookup") == "pending" for r in reports):
        geocode.resolve_pending()
    org = organisation.get()
    for r in reports:
        r["outside_area"] = organisation.outside(org, r.get("latitude"), r.get("longitude"))
        if r.get("source_file_id") and str(r.get("source_file") or "").lower().endswith(IMAGE_TYPES):
            r["photo_url"] = sign_file_url(r["source_file_id"])
    reports.sort(key=lambda r: (-(r.get("priority_score") or 0), r.get("created_at") or ""))
    return reports


@router.get("/{report_id}")
def get_report(report_id: str):
    _, data = _doc_or_404(report_id)
    return {**data, "id": report_id}


@router.get("/{report_id}/briefing")
def get_report_briefing(report_id: str, refresh: bool = False, user: Principal = Depends(current_user)):
    """
    Strategic Briefing Layer: matches the nearest suitable volunteers (1 lead + 2 support)
    and produces an AI action plan. The plan is cached on the report.
    """
    ref, report_data = _doc_or_404(report_id)

    strategic = get_strategic_matches(report_id, dict(report_data))
    team = [accounts.public(v) for v in strategic["matched_volunteers"]]

    # Once a team is deployed, show the actual team (with roles) instead of fresh matches.
    deployed = report_data.get("deployed_team") or []
    if deployed and report_data.get("status") in ("deployed", "resolved"):
        roles = report_data.get("deployed_roles") or {}
        inc = strategic["incident"]
        vols = get_db().collection("volunteers")
        team = []
        for vid in deployed:
            vdoc = vols.document(vid).get()
            if not vdoc.exists:
                continue
            v = {**accounts.public(vdoc.to_dict() or {}), "id": vid, "team_role": roles.get(vid, "Support")}
            if v.get("latitude") is not None and inc.get("latitude") is not None:
                v["distance_km"] = round(_haversine_km(inc["latitude"], inc["longitude"], v["latitude"], v["longitude"]), 2)
            team.append(v)
        team.sort(key=lambda v: v["team_role"] != "Lead")

    briefing = report_data.get("briefing")
    if (refresh and user.is_coordinator) or not isinstance(briefing, dict) or briefing.get("source") != "gemini":
        try:
            briefing = generate_strategic_brief(report_data, team)
        except Exception as e:
            logger.warning("Gemini briefing unavailable (%s); using offline briefing.", e)
            briefing = heuristics.brief(report_data, team)
        ref.update({"briefing": briefing})

    return {
        "report_id": report_id,
        "status": report_data.get("status"),
        "briefing": briefing,
        "strategy_text": briefing.get("deployment_strategy", ""),
        "matched_volunteers": team,
        "incident": strategic["incident"],
    }


class LocationRequest(BaseModel):
    """Either a spot on the map, or a place name to look up."""
    location: str | None = Field(None, max_length=200)
    latitude: float | None = Field(None, ge=-90, le=90)
    longitude: float | None = Field(None, ge=-180, le=180)


@router.put("/{report_id}/location", dependencies=_coordinator)
def set_location(report_id: str, body: LocationRequest):
    ref, data = _doc_or_404(report_id)
    name = " ".join((body.location or "").split())
    changes: dict = {"location": name} if name else {}
    if body.latitude is not None and body.longitude is not None:
        changes.update({"latitude": body.latitude, "longitude": body.longitude, "location_source": "map",
                        "location_match": None, "location_lookup": "done"})
    elif name:
        found = geocode.location_fields(name)
        if found["location_lookup"] == "pending":
            raise HTTPException(status_code=503, detail="Place lookup isn't reachable. Pick the spot on the map instead.")
        if found["latitude"] is None:
            raise HTTPException(status_code=404, detail=f"Couldn't find \"{name}\". Add the town or district, or pick the spot on the map.")
        changes.update(found)
    else:
        raise HTTPException(status_code=400, detail="Give a place name or a spot on the map.")
    if name:
        changes["edited_fields"] = sorted({*(data.get("edited_fields") or []), "location"})
    ref.update(changes)
    activity.log("Set a location", changes.get("location") or data.get("location"))
    return {**data, **changes, "id": report_id}


class IncidentEdit(BaseModel):
    category: str | None = Field(None, max_length=200)
    un_cluster: Literal[tuple(CLUSTERS)] | None = None
    raw_transcription: str | None = Field(None, max_length=10000)
    gap_analysis: str | None = Field(None, max_length=1000)
    priority_score: float | None = Field(None, ge=0, le=10)


@router.put("/{report_id}", dependencies=_coordinator)
def edit_report(report_id: str, body: IncidentEdit):
    """Correct what the analysis got wrong. Edited fields are never overwritten by a later analysis."""
    ref, data = _doc_or_404(report_id)
    changes = {k: (v.strip() if isinstance(v, str) else v) for k, v in body.model_dump(exclude_none=True).items()}
    changes = {k: v for k, v in changes.items() if v != data.get(k)}
    if changes.get("raw_transcription") == "":
        raise HTTPException(status_code=400, detail="Describe the situation.")
    if not changes:
        return {**data, "id": report_id}
    edited = {*(data.get("edited_fields") or []), *changes}
    if "priority_score" in changes:
        who = (activity.actor.get() or {}).get("name") or "a coordinator"
        changes["priority_reasoning"] = f"Priority set by {who}."
        edited |= {"priority_reasoning", "priority_breakdown"}
    changes.update(edited_fields=sorted(edited), briefing=None)
    ref.update(changes)
    activity.log("Edited an incident", data.get("location"))
    return {**data, **changes, "id": report_id}


@router.post("/{report_id}/analyse", dependencies=_coordinator)
def analyse_again(report_id: str):
    _, data = _doc_or_404(report_id)
    if not data.get("source_file_id"):
        raise HTTPException(status_code=409, detail="The original file isn't available any more.")
    if not reanalysis.reanalyse(report_id):
        raise HTTPException(status_code=503, detail="Gemini isn't available right now. The report stays in line and is tried again automatically.")
    activity.log("Had an incident analysed again", data.get("location"))
    return {**_doc_or_404(report_id)[1], "id": report_id}


class DeployRequest(BaseModel):
    volunteer_ids: list[str] = []
    lead_id: str | None = None


@router.post("/{report_id}/deploy", dependencies=_coordinator)
def deploy_team(report_id: str, body: DeployRequest):
    ids = list(dict.fromkeys(body.volunteer_ids))
    if not ids:
        raise HTTPException(status_code=400, detail="Choose at least one volunteer.")
    with _updates_lock:
        ref, data = _doc_or_404(report_id)
        if data.get("status") == "deployed":
            raise HTTPException(status_code=409, detail="A team is already deployed to this incident.")
        vols = get_db().collection("volunteers")
        team = {vid: vols.document(vid).get() for vid in ids}
        # Check everyone first, so a problem with one person doesn't leave half a team assigned.
        for doc in team.values():
            v = doc.to_dict() or {}
            if not doc.exists:
                raise HTTPException(status_code=409, detail="Someone in this team was removed. Refresh and choose again.")
            if v.get("status") == "off_duty":
                raise HTTPException(status_code=409, detail=f"{v.get('name')} is off duty now. Choose someone else.")
            if int(v.get("active_missions") or 0) > 2:
                raise HTTPException(status_code=409, detail=f"{v.get('name')} already has three missions. Choose someone else.")
        lead = body.lead_id if body.lead_id in ids else ids[0]
        ref.update({
            "status": "deployed",
            "deployed_team": ids,
            "deployed_roles": {vid: ("Lead" if vid == lead else "Support") for vid in ids},
            "deployed_at": datetime.now(timezone.utc).isoformat(),
            "resolved_at": None,
            "mission_updates": [],
        })
        names = []
        for vid, doc in team.items():
            v = doc.to_dict() or {}
            active = int(v.get("active_missions") or 0) + 1
            vols.document(vid).update({"active_missions": active, "status": "deployed" if active > 2 else "available"})
            names.append(v.get("name"))
    activity.log(f"Sent {', '.join(names)} to an incident", data.get("location"))
    return {"report_id": report_id, "status": "deployed", "deployed": names}


class StatusRequest(BaseModel):
    status: Literal["pending_review", "resolved"]


@router.post("/{report_id}/status", dependencies=_coordinator)
def set_status(report_id: str, body: StatusRequest):
    with _updates_lock:
        ref, data = _doc_or_404(report_id)
        # Free up volunteers when a deployed incident is resolved / reopened.
        if data.get("status") == "deployed":
            release_team(data)
        changes: dict = {"status": body.status}
        if body.status == "resolved":
            changes["resolved_at"] = datetime.now(timezone.utc).isoformat()
        else:
            # The old team isn't on it any more. Their phones may still have updates to send.
            changes.update(resolved_at=None, deployed_team=[], deployed_roles={},
                           previous_team=data.get("deployed_team") or data.get("previous_team") or [])
        ref.update(changes)
    activity.log("Resolved an incident" if body.status == "resolved" else "Reopened an incident", data.get("location"))
    return {"report_id": report_id, "status": body.status}


@router.delete("/{report_id}", dependencies=_coordinator)
def delete_report(report_id: str):
    """Removes the incident and its photo, recording or document for good."""
    with _updates_lock:
        ref, data = _doc_or_404(report_id)
        if data.get("status") == "deployed":
            release_team(data)
        ref.delete()
    if data.get("source_file_id"):
        StorageService.delete_file(data["source_file_id"])
    activity.log("Deleted an incident", data.get("location"))
    return {"status": "success"}


def completed_volunteers(report: dict) -> set[str]:
    return {u.get("volunteer_id") for u in report.get("mission_updates") or [] if u.get("status") == "completed"}


def release_team(report: dict, only: list[str] | None = None) -> None:
    """Decrement active_missions for team members who haven't already been released."""
    done = completed_volunteers(report)
    vols = get_db().collection("volunteers")
    for vid in only if only is not None else (report.get("deployed_team") or []):
        if only is None and vid in done:
            continue
        vdoc = vols.document(vid).get()
        if vdoc.exists:
            v = vdoc.to_dict() or {}
            active = max(0, int(v.get("active_missions") or 0) - 1)
            update = {"active_missions": active}
            if v.get("status") == "deployed":
                update["status"] = "available"
            vols.document(vid).update(update)


MissionStatus = Literal["en_route", "on_site", "completed", "offered", "note"]


class MissionUpdate(BaseModel):
    volunteer_id: str
    status: MissionStatus
    note: str | None = None
    client_id: str | None = None  # makes retries from a phone's outbox safe
    at: str | None = None  # when it happened, which may be long before it syncs


@router.post("/{report_id}/updates")
def add_mission_update(report_id: str, body: MissionUpdate, user: Principal = Depends(current_user)):
    """Field updates from volunteers (shown in the coordinator's incident drawer)."""
    if not user.can_act_as(body.volunteer_id):
        raise HTTPException(status_code=403, detail="You can only post your own updates.")
    return apply_mission_update(
        report_id, body.volunteer_id, body.status, body.note, client_id=body.client_id, at=body.at
    )


def apply_mission_update(
    report_id: str,
    volunteer_id: str,
    status: str,
    note: str | None = None,
    *,
    client_id: str | None = None,
    at: str | None = None,
) -> dict:
    if status not in MissionStatus.__args__:
        raise HTTPException(status_code=400, detail=f"Unknown status: {status}")
    client_id = valid_client_id(client_id)
    with _updates_lock:
        ref, data = _doc_or_404(report_id)
        existing = list(data.get("mission_updates") or [])
        if client_id:
            for u in existing:
                if u.get("client_id") == client_id:
                    return {"report_id": report_id, "update": u, "status": data.get("status"), "duplicate": True}

        vref = get_db().collection("volunteers").document(volunteer_id)
        vdoc = vref.get()
        if not vdoc.exists:
            raise HTTPException(status_code=404, detail="Volunteer not found")
        volunteer = vdoc.to_dict() or {}
        team = data.get("deployed_team") or []
        allowed = [*team, *(data.get("previous_team") or [])]
        if status in ("en_route", "on_site", "completed") and volunteer_id not in allowed:
            raise HTTPException(status_code=403, detail="You are not assigned to this incident.")
        if status == "completed" and volunteer_id in completed_volunteers(data):
            raise HTTPException(status_code=409, detail="You already completed this mission.")

        update = {
            "volunteer_id": volunteer_id,
            "volunteer_name": volunteer.get("name"),
            "status": status,
            "note": (note or "").strip() or None,
            "at": client_time(at),
            "client_id": client_id,
        }
        # Late arrivals slot into the timeline where they happened. The sort is stable,
        # so updates from one phone keep the order they were made in.
        updates = sorted(existing + [update], key=lambda u: u.get("at") or "")
        changes = {"mission_updates": updates}

        if status == "completed":
            # If a coordinator already closed the incident, the team was released then.
            on_it = data.get("status") == "deployed" and volunteer_id in team
            if on_it:
                release_team(data, only=[volunteer_id])
            vref.update({"missions_completed": int(volunteer.get("missions_completed") or 0) + 1})
            if on_it and set(team) <= completed_volunteers({"mission_updates": updates}):
                # whole team done -> incident resolved
                changes.update(status="resolved", resolved_at=datetime.now(timezone.utc).isoformat())
        ref.update(changes)
        return {"report_id": report_id, "update": update, "status": changes.get("status", data.get("status"))}
