import logging
import os
import re
import uuid
from datetime import datetime, timezone
from pathlib import Path

from fastapi import UploadFile

from app.services.firebase_service import backend_name, get_db

logger = logging.getLogger(__name__)

_PROJECT_ROOT = Path(__file__).resolve().parents[2]
LOCAL_UPLOAD_DIR = Path(os.getenv("UPLOAD_DIR") or _PROJECT_ROOT / "uploads" / "raw_files")


def local_path(meta: dict) -> Path | None:
    """Where the file is now, which changes when the data moves to another computer."""
    stored = meta.get("localPath")
    if not stored:
        return None
    if Path(stored).is_file():
        return Path(stored)
    moved = LOCAL_UPLOAD_DIR / stored.replace("\\", "/").rsplit("/", 1)[-1]
    return moved if moved.is_file() else None


def _safe_name(name: str) -> str:
    """Works as a file name on every system, whatever the phone called it."""
    name = re.sub(r'[\x00-\x1f<>:"/\\|?*]', "_", name).strip(" .")
    stem, ext = os.path.splitext(name)
    return (stem[:80] + ext[:10]) or "file"


def _file_type(file_name: str) -> str:
    ext = os.path.splitext(file_name)[1].lower()
    if ext in (".jpg", ".jpeg", ".png", ".gif", ".webp", ".bmp"):
        return "image"
    if ext in (".wav", ".mp3", ".ogg", ".flac", ".m4a", ".aac"):
        return "audio"
    if ext == ".pdf":
        return "pdf"
    if ext in (".json", ".csv", ".xlsx", ".txt", ".md"):
        return "form"  # KoboToolbox exports, typed notes, etc.
    return "other"


class StorageService:
    @staticmethod
    def save_bytes(content: bytes, file_name: str, content_type: str | None, uploaded_by: str = "Coordinator", file_id: str | None = None) -> dict:
        """Save a file to the local vault (and Firebase Storage when configured)."""
        file_id = file_id or str(uuid.uuid4())
        file_name = os.path.basename(file_name or "unknown") or "unknown"

        LOCAL_UPLOAD_DIR.mkdir(parents=True, exist_ok=True)
        path = LOCAL_UPLOAD_DIR / f"{file_id}_{_safe_name(file_name)}"
        path.write_bytes(content)
        file_url = f"/files/{file_id}/download"

        if backend_name() == "firestore" and os.getenv("FIREBASE_STORAGE_BUCKET"):
            try:
                from firebase_admin import storage

                blob = storage.bucket().blob(f"raw_uploads/{file_id}_{file_name}")
                blob.upload_from_string(content, content_type=content_type)
                file_url = f"gs://{blob.bucket.name}/{blob.name}"
            except Exception as e:
                logger.warning("Firebase Storage upload failed, keeping local copy only: %s", e)

        metadata = {
            "id": file_id,
            "fileName": file_name,
            "fileType": _file_type(file_name),
            "contentType": content_type,
            "size": len(content),
            "uploadedBy": uploaded_by,
            "timestamp": datetime.now(timezone.utc).isoformat(),
            "isProcessed": False,
            "url": file_url,
            "localPath": str(path),
        }
        get_db().collection("raw_files").document(file_id).set(metadata)
        return metadata

    @staticmethod
    async def upload_file(file: UploadFile, uploaded_by: str = "Coordinator") -> dict:
        content = await file.read()
        return StorageService.save_bytes(content, file.filename or "unknown", file.content_type, uploaded_by)

    @staticmethod
    def get_file(file_id: str) -> dict | None:
        doc = get_db().collection("raw_files").document(file_id).get()
        return doc.to_dict() if doc.exists else None

    @staticmethod
    def delete_file(file_id: str) -> bool:
        try:
            doc_ref = get_db().collection("raw_files").document(file_id)
            doc = doc_ref.get()
            if not doc.exists:
                return False
            data = doc.to_dict() or {}
            doc_ref.delete()

            path = local_path(data)
            if path and path.resolve().is_relative_to(LOCAL_UPLOAD_DIR.resolve()):
                path.unlink(missing_ok=True)

            url = data.get("url", "")
            if url.startswith("gs://"):
                try:
                    from firebase_admin import storage

                    storage.bucket().blob(url.split("/", 3)[3]).delete()
                except Exception as e:
                    logger.warning("Failed to delete from Firebase Storage: %s", e)
            return True
        except Exception as e:
            logger.error("Delete file failed: %s", e)
            return False

    @staticmethod
    def search_files(query: str) -> list:
        q = (query or "").lower()
        results = []
        for doc in get_db().collection("raw_files").stream():
            data = doc.to_dict() or {}
            if q in data.get("fileName", "").lower() or q in data.get("fileType", "").lower():
                data.pop("localPath", None)
                results.append(data)
        return sorted(results, key=lambda x: x.get("timestamp", ""), reverse=True)
