from fastapi import APIRouter, UploadFile, File, HTTPException, Form
from typing import Optional

from app.services.storage_service import StorageService

router = APIRouter(prefix="/files", tags=["files"])

@router.post("/upload")
async def upload_file(
    file: UploadFile = File(...),
    uploaded_by: str = Form("demo_user")
):
    """
    Upload a file to Firebase Storage and save metadata to Firestore.
    """
    try:
        metadata = await StorageService.upload_file(file, uploaded_by)
        return metadata
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))

@router.delete("/{file_id}")
async def delete_file(file_id: str):
    """
    Delete a file by ID.
    """
    success = StorageService.delete_file(file_id)
    if not success:
        raise HTTPException(status_code=404, detail="File not found or failed to delete")
    return {"status": "success", "message": f"File {file_id} deleted."}

@router.get("/search")
async def search_files(query: Optional[str] = ""):
    """
    Search files by name or type.
    """
    results = StorageService.search_files(query)
    return results
