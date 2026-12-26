"""
Field bundles: when a volunteer has no signal for days, their phone can export its
unsent work to a file. Anyone can carry that file (USB stick, Bluetooth, memory card)
to a coordinator, who imports it here. Items keep their client_id, so if the phone
later finds signal and sends the same items itself, nothing is duplicated.
"""

import base64
import json
import logging

from fastapi import APIRouter, Depends, HTTPException, UploadFile
from fastapi.concurrency import run_in_threadpool

from app.routes.reports import apply_mission_update
from app.services import activity
from app.services.auth import require_coordinator
from app.services.firebase_service import get_db, pinned_workspace
from app.services.ingest import ingest_report

logger = logging.getLogger(__name__)
router = APIRouter(prefix="/sync", tags=["sync"])

MAX_BUNDLE_BYTES = 200 * 1024 * 1024


def _import_item(item: dict, volunteer: dict) -> dict:
    p = item.get("payload") or {}
    kind, cid, at = item.get("kind"), item.get("client_id"), item.get("created_at")
    if kind == "report":
        f = item.get("file") or {}
        r = ingest_report(
            base64.b64decode(f.get("data") or ""),
            f.get("name") or "report.txt",
            location=str(p.get("location") or ""),
            reported_by=volunteer["name"],
            notes=str(p.get("notes") or ""),
            volunteer_id=volunteer["id"],
            client_id=cid,
            captured_at=at,
            latitude=p.get("latitude"),
            longitude=p.get("longitude"),
        )
        return {"duplicate": bool(r.get("duplicate")), "report_id": r["id"]}
    if kind == "update":
        r = apply_mission_update(
            p["report_id"], volunteer["id"], p["status"], p.get("note"), client_id=cid, at=at
        )
        return {"duplicate": bool(r.get("duplicate")), "report_id": p["report_id"]}
    if kind == "availability":
        # Only useful live; a days-old availability change would be misleading.
        return {"duplicate": True}
    raise ValueError(f"Unknown item type: {kind}")


def _import_bundle(raw: bytes) -> dict:
    with pinned_workspace():
        return _import_items(raw)


def _import_items(raw: bytes) -> dict:
    try:
        bundle = json.loads(raw)
        assert bundle["format"] == "syntropy-bundle"
        items, volunteer_id = bundle["items"], bundle["volunteer_id"]
    except (ValueError, KeyError, TypeError, AssertionError):
        raise HTTPException(status_code=400, detail="This isn't a Syntropy field bundle.")
    vdoc = get_db().collection("volunteers").document(str(volunteer_id)).get()
    if not vdoc.exists:
        raise HTTPException(status_code=404, detail="The volunteer in this bundle isn't registered here.")
    volunteer = {"id": vdoc.id, "name": (vdoc.to_dict() or {}).get("name") or "Volunteer"}

    imported, duplicates, errors = 0, 0, []
    for item in items:
        try:
            if _import_item(item, volunteer)["duplicate"]:
                duplicates += 1
            else:
                imported += 1
        except HTTPException as e:
            errors.append(str(e.detail))
        except Exception:
            logger.exception("Bundle item failed")
            errors.append("One item was damaged and couldn't be read.")
    activity.log(f"Imported {imported} items from a phone", volunteer["name"])
    return {"volunteer": volunteer["name"], "imported": imported, "duplicates": duplicates, "errors": errors}


@router.post("/bundle", dependencies=[Depends(require_coordinator)])
async def import_bundle(file: UploadFile):
    raw = await file.read()
    if len(raw) > MAX_BUNDLE_BYTES:
        raise HTTPException(status_code=413, detail="Bundle too large (max 200 MB).")
    return await run_in_threadpool(_import_bundle, raw)
