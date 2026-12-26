"""Staff accounts, organisation settings, the activity log, exports and backups."""

import csv
import io
import tempfile
from pathlib import Path
from typing import Literal

from fastapi import APIRouter, Depends, HTTPException, Response
from fastapi.responses import FileResponse
from pydantic import BaseModel, Field
from starlette.background import BackgroundTask

from app.services import activity, backup, geocode, organisation, passwords, staff
from app.services.auth import (
    Principal, current_user, require_admin, require_coordinator, sign_export_url, verify_export_link,
)
from app.services.firebase_service import get_db, pinned_workspace, reset_demo_data, workspace

router = APIRouter(tags=["admin"])


# -- Staff ------------------------------------------------------------------------
class StaffRequest(BaseModel):
    name: str = Field(min_length=1, max_length=120)
    username: str = Field(max_length=40)
    admin: bool = False


@router.get("/staff", dependencies=[Depends(require_admin)])
def list_staff():
    return [staff.public(s) for s in staff.all_staff()]


@router.post("/staff", dependencies=[Depends(require_admin)])
def add_staff(body: StaffRequest):
    """The password is only ever shown in this response."""
    password = passwords.new_password(10)
    s = staff.create(body.name, body.username, password, body.admin)
    activity.log("Added a coordinator", s["name"])
    return {"staff": staff.public(s), "password": password}


class StaffRole(BaseModel):
    admin: bool


@router.put("/staff/{staff_id}")
def set_staff_role(staff_id: str, body: StaffRole, _: Principal = Depends(require_admin)):
    s = staff.or_404(staff_id)
    if not body.admin:
        staff.require_another_admin(s)
    staff.update(staff_id, {"admin": body.admin})
    activity.log("Gave admin rights" if body.admin else "Removed admin rights", s["name"])
    return staff.public({**s, "admin": body.admin})


@router.post("/staff/{staff_id}/password")
def reset_staff_password(staff_id: str, user: Principal = Depends(require_admin)):
    if staff_id == user.sub:
        raise HTTPException(status_code=409, detail="Use Change password for your own account.")
    s, password = staff.or_404(staff_id), passwords.new_password(10)
    staff.set_password(s, password)
    activity.log("Set a new password", s["name"])
    return {"username": s["username"], "password": password}


@router.delete("/staff/{staff_id}")
def remove_staff(staff_id: str, user: Principal = Depends(require_admin)):
    if staff_id == user.sub:
        raise HTTPException(status_code=409, detail="You can't remove your own account.")
    activity.log("Removed a coordinator", staff.remove(staff_id)["name"])
    return {"status": "removed"}


# -- Organisation -------------------------------------------------------------------
@router.get("/organisation", dependencies=[Depends(current_user)])
def get_organisation():
    return organisation.get()


class OrganisationRequest(BaseModel):
    name: str = Field(min_length=1, max_length=120)
    area: str = Field("", max_length=200)
    radius_km: int = Field(40, ge=0, le=3000)  # 0: works anywhere
    latitude: float | None = Field(None, ge=-90, le=90)
    longitude: float | None = Field(None, ge=-180, le=180)


@router.put("/organisation", dependencies=[Depends(require_admin)])
def save_organisation(body: OrganisationRequest):
    old = organisation.get()
    changes: dict = {"name": " ".join(body.name.split()), "radius_km": body.radius_km}
    area = " ".join(body.area.split()) or old["area"]
    if body.latitude is not None and body.longitude is not None:
        changes.update(area=area, latitude=body.latitude, longitude=body.longitude)
    elif area != old["area"]:
        try:
            hit = geocode.lookup(area, anywhere=True)
        except geocode.GeocoderUnavailable:
            raise HTTPException(status_code=503, detail="Place lookup isn't reachable. Try again in a minute.")
        if hit is None:
            raise HTTPException(status_code=404, detail=f"Couldn't find \"{area}\". Use the name of a city or town.")
        changes.update(area=area, latitude=hit["latitude"], longitude=hit["longitude"])
    org = organisation.save(changes)
    activity.log("Changed the organisation's settings")
    return org


@router.get("/activity", dependencies=[Depends(require_coordinator)])
def list_activity(limit: int = 100):
    return activity.recent(max(1, min(limit, 500)))


@router.post("/admin/reset-demo", dependencies=[Depends(require_coordinator)])
def reset_demo():
    """Restore the demo dataset. Real data is stored separately and never touched."""
    if workspace() != "demo":
        raise HTTPException(status_code=409, detail="Switch to demo data first.")
    return {"status": "reset", "counts": reset_demo_data()}


# -- Exports ---------------------------------------------------------------------------
_COLUMNS = {
    "incidents.csv": ("reports", {
        "Reported": "created_at", "Status": "status", "Type of need": "un_cluster", "Category": "category",
        "Priority (0-10)": "priority_score", "Place": "location", "Latitude": "latitude", "Longitude": "longitude",
        "Situation": "raw_transcription", "What's needed": "gap_analysis", "Reported by": "reported_by",
        "Resolved": "resolved_at", "ID": "id"}),
    "volunteers.csv": ("volunteers", {
        "Name": "name", "Phone": "phone", "Skill": "specialty", "Experience": "experience_level", "Area": "location",
        "Languages": "languages", "Equipment": "available_assets", "Username": "username", "Status": "status",
        "Missions completed": "missions_completed", "Joined": "joined"}),
}
Kind = Literal["incidents.csv", "volunteers.csv", "backup.zip"]


def _cell(value) -> str:
    text = ", ".join(map(str, value)) if isinstance(value, list) else "" if value is None else str(value)
    # Spreadsheets run cells that start like this as formulas. Phone numbers and negatives are fine.
    if text[:1] in "=+-@\t\r" and not text[1:].replace(" ", "").replace(".", "", 1).isdigit():
        return "'" + text
    return text


@router.post("/exports/{kind}/link")
def export_link(kind: Kind, user: Principal = Depends(require_coordinator)):
    if kind == "backup.zip":
        if not user.admin:
            raise HTTPException(status_code=403, detail="Only admins can do this.")
        backup.require_supported()
    activity.log("Downloaded data", kind)
    return {"url": sign_export_url(kind)}


@router.get("/exports/{kind}", include_in_schema=False)
def export(kind: Kind, ws: str = "", exp: int = 0, sig: str = ""):
    if not verify_export_link(kind, ws, exp, sig):
        raise HTTPException(status_code=403, detail="This link has expired. Download it again from the app.")
    with pinned_workspace(ws):
        if kind == "backup.zip":
            folder = tempfile.TemporaryDirectory(prefix="syntropy-")
            path = backup.write_zip(Path(folder.name) / backup.zip_name())
            return FileResponse(path, filename=path.name, media_type="application/zip",
                                background=BackgroundTask(folder.cleanup))
        collection, columns = _COLUMNS[kind]
        rows = [{**(d.to_dict() or {}), "id": d.id} for d in get_db().collection(collection).stream()]
    rows.sort(key=lambda r: str(r.get("created_at") or r.get("name") or ""))
    out = io.StringIO()
    w = csv.writer(out)
    w.writerow(columns)
    w.writerows([_cell(r.get(f)) for f in columns.values()] for r in rows)
    return Response("\ufeff" + out.getvalue(), media_type="text/csv; charset=utf-8",
                    headers={"Content-Disposition": f'attachment; filename="{kind}"'})
