import logging
import threading
from datetime import datetime, timezone
from typing import Literal

from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel

from app.services import heuristics
from app.services.ai_services import generate_strategic_brief
from app.services.auth import Principal, current_user, require_coordinator
from app.services.firebase_service import get_db
from app.services.ingest import client_time, valid_client_id
from app.services.matcher_service import _haversine_km, get_strategic_matches

logger = logging.getLogger(__name__)

router = APIRouter(prefix="/reports", tags=["reports"], dependencies=[Depends(current_user)])
_coordinator = [Depends(require_coordinator)]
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

    try:
        strategic = get_strategic_matches(report_id, dict(report_data))
    except Exception as e:
        logger.exception("Volunteer matching failed")
        raise HTTPException(status_code=500, detail=f"Volunteer matching failed: {e}")
    team = strategic["matched_volunteers"]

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
            v = {**(vdoc.to_dict() or {}), "id": vid, "team_role": roles.get(vid, "Support")}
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


class DeployRequest(BaseModel):
    volunteer_ids: list[str] = []
    lead_id: str | None = None


@router.post("/{report_id}/deploy", dependencies=_coordinator)
def deploy_team(report_id: str, body: DeployRequest):
    ref, data = _doc_or_404(report_id)
    if data.get("status") == "deployed":
        raise HTTPException(status_code=409, detail="A team is already deployed to this incident.")

    vols = get_db().collection("volunteers")
    deployed = []
    for vid in body.volunteer_ids:
        vref = vols.document(vid)
        vdoc = vref.get()
        if not vdoc.exists:
            continue
        v = vdoc.to_dict() or {}
        active = int(v.get("active_missions") or 0) + 1
        vref.update({"active_missions": active, "status": "deployed" if active > 2 else "available"})
        deployed.append(v.get("name"))

    lead = body.lead_id if body.lead_id in body.volunteer_ids else (body.volunteer_ids[:1] or [None])[0]
    ref.update({
        "status": "deployed",
        "deployed_team": body.volunteer_ids,
        "deployed_roles": {vid: ("Lead" if vid == lead else "Support") for vid in body.volunteer_ids},
        "deployed_at": datetime.now(timezone.utc).isoformat(),
        "mission_updates": [],
    })
    return {"report_id": report_id, "status": "deployed", "deployed": deployed}


class StatusRequest(BaseModel):
    status: Literal["pending_review", "deployed", "resolved"]


@router.post("/{report_id}/status", dependencies=_coordinator)
def set_status(report_id: str, body: StatusRequest):
    ref, data = _doc_or_404(report_id)
    # Free up volunteers when a deployed incident is resolved / reopened.
    if data.get("status") == "deployed" and body.status != "deployed":
        release_team(data)
    ref.update({"status": body.status})
    return {"report_id": report_id, "status": body.status}


@router.delete("/{report_id}", dependencies=_coordinator)
def delete_report(report_id: str):
    ref, _ = _doc_or_404(report_id)
    ref.delete()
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
        if status in ("en_route", "on_site", "completed") and volunteer_id not in team:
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
            if data.get("status") == "deployed":
                release_team(data, only=[volunteer_id])
            vref.update({"missions_completed": int(volunteer.get("missions_completed") or 0) + 1})
            if team and set(team) <= completed_volunteers({"mission_updates": updates}):
                changes["status"] = "resolved"  # whole team done -> incident resolved
        ref.update(changes)
        return {"report_id": report_id, "update": update, "status": changes.get("status", data.get("status"))}
