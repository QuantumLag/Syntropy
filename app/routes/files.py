import os
from typing import Optional

from fastapi import APIRouter, Depends, File, Form, HTTPException, UploadFile
from fastapi.responses import FileResponse

from app.services import activity
from app.services.auth import require_coordinator, sign_file_url, verify_file_link
from app.services.extractor import mime_for
from app.services.firebase_service import pinned_workspace
from app.services.storage_service import StorageService, local_path

router = APIRouter(prefix="/files", tags=["files"])


@router.post("/upload", dependencies=[Depends(require_coordinator)])
async def upload_file(file: UploadFile = File(...), uploaded_by: str = Form("Coordinator", max_length=120)):
    """Store a raw file in the vault without AI processing."""
    metadata = await StorageService.upload_file(file, uploaded_by)
    metadata.pop("localPath", None)
    activity.log("Added a file", metadata["fileName"])
    return metadata


@router.get("/search", dependencies=[Depends(require_coordinator)])
def search_files(query: Optional[str] = ""):
    """Search files by name or type (empty query lists everything)."""
    files = StorageService.search_files(query or "")
    for f in files:
        if str(f.get("url") or "").startswith("/files/"):
            f["url"] = sign_file_url(f["id"])
    return files


# Anything else could be a web page that runs as if it were part of this app.
_SAFE_TO_SHOW = (".jpg", ".jpeg", ".png", ".gif", ".bmp", ".webp", ".wav", ".mp3", ".ogg", ".flac", ".m4a", ".aac",
                 ".pdf", ".txt", ".md", ".csv")


@router.get("/{file_id}/download")
def download_file(file_id: str, ws: str = "", exp: int = 0, sig: str = ""):
    if not verify_file_link(file_id, ws, exp, sig):
        raise HTTPException(status_code=403, detail="This link has expired. Refresh the page and open the file again.")
    with pinned_workspace(ws):
        meta = StorageService.get_file(file_id)
    path = local_path(meta or {})
    if path is None:
        raise HTTPException(status_code=404, detail="File not found")
    name = meta.get("fileName") or path.name
    ext = os.path.splitext(name)[1].lower()
    show = ext in _SAFE_TO_SHOW
    media = ("text/plain; charset=utf-8" if ext in (".txt", ".md", ".csv") else mime_for(name)) if show \
        else "application/octet-stream"
    return FileResponse(path, filename=name, media_type=media,
                        content_disposition_type="inline" if show else "attachment",
                        headers={"Cache-Control": "private, max-age=3600"})


@router.delete("/{file_id}", dependencies=[Depends(require_coordinator)])
def delete_file(file_id: str):
    meta = StorageService.get_file(file_id)
    if meta is None or not StorageService.delete_file(file_id):
        raise HTTPException(status_code=404, detail="File not found")
    activity.log("Deleted a file", meta.get("fileName"))
    return {"status": "success", "message": f"File {file_id} deleted."}
