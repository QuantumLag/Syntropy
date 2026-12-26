from typing import Optional

from fastapi import APIRouter, Depends, File, Form, HTTPException, UploadFile
from fastapi.responses import FileResponse

from app.services.auth import require_coordinator, sign_file_url, verify_file_link
from app.services.storage_service import StorageService

router = APIRouter(prefix="/files", tags=["files"])


@router.post("/upload", dependencies=[Depends(require_coordinator)])
async def upload_file(file: UploadFile = File(...), uploaded_by: str = Form("demo_user")):
    """Store a raw file in the vault without AI processing."""
    try:
        metadata = await StorageService.upload_file(file, uploaded_by)
        metadata.pop("localPath", None)
        return metadata
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))


@router.get("/search", dependencies=[Depends(require_coordinator)])
async def search_files(query: Optional[str] = ""):
    """Search files by name or type (empty query lists everything)."""
    files = StorageService.search_files(query or "")
    for f in files:
        if str(f.get("url") or "").startswith("/files/"):
            f["url"] = sign_file_url(f["id"])
    return files


@router.get("/{file_id}/download")
def download_file(file_id: str, exp: int = 0, sig: str = ""):
    if not verify_file_link(file_id, exp, sig):
        raise HTTPException(status_code=403, detail="This link has expired. Refresh the vault and open the file again.")
    meta = StorageService.get_file(file_id)
    path = (meta or {}).get("localPath")
    if not path:
        raise HTTPException(status_code=404, detail="File not found")
    try:
        return FileResponse(path, filename=meta.get("fileName"), content_disposition_type="inline")
    except RuntimeError:
        raise HTTPException(status_code=404, detail="File missing on disk")


@router.delete("/{file_id}", dependencies=[Depends(require_coordinator)])
async def delete_file(file_id: str):
    if not StorageService.delete_file(file_id):
        raise HTTPException(status_code=404, detail="File not found or failed to delete")
    return {"status": "success", "message": f"File {file_id} deleted."}
