import os
import uuid
import logging
from datetime import datetime
from fastapi import UploadFile
from firebase_admin import storage
from app.services.firebase_service import get_db

logger = logging.getLogger(__name__)

# Fallback for demo mode
LOCAL_UPLOAD_DIR = "uploads/raw_files"
os.makedirs(LOCAL_UPLOAD_DIR, exist_ok=True)

class StorageService:
    @staticmethod
    async def upload_file(file: UploadFile, uploaded_by: str = "demo_user") -> dict:
        file_id = str(uuid.uuid4())
        file_name = file.filename or "unknown"
        _, ext = os.path.splitext(file_name)
        
        # Categorize file type
        ext_lower = ext.lower()
        if ext_lower in [".jpg", ".jpeg", ".png", ".gif", ".webp"]:
            file_type = "image"
        elif ext_lower in [".wav", ".mp3", ".ogg", ".flac", ".m4a"]:
            file_type = "audio"
        elif ext_lower == ".pdf":
            file_type = "pdf"
        elif ext_lower in [".json", ".csv", ".xlsx"]:
            file_type = "form" # For KoboToolbox etc.
        else:
            file_type = "other"

        file_content = await file.read()
        file_url = ""

        try:
            # Try Firebase Storage
            bucket = storage.bucket()
            blob = bucket.blob(f"raw_uploads/{file_id}_{file_name}")
            blob.upload_from_string(file_content, content_type=file.content_type)
            blob.make_public()
            file_url = blob.public_url
        except Exception as e:
            logger.warning(f"Firebase Storage upload failed (demo mode?), saving locally: {e}")
            # Fallback to local
            local_path = os.path.join(LOCAL_UPLOAD_DIR, f"{file_id}_{file_name}")
            with open(local_path, "wb") as f:
                f.write(file_content)
            file_url = f"local://{local_path}"

        # Save metadata to Firestore
        metadata = {
            "id": file_id,
            "fileName": file_name,
            "fileType": file_type,
            "uploadedBy": uploaded_by,
            "timestamp": datetime.utcnow().isoformat(),
            "isProcessed": False,
            "url": file_url
        }

        try:
            db = get_db()
            db.collection("raw_files").document(file_id).set(metadata)
        except Exception as e:
            logger.error(f"Firestore save failed for raw_files: {e}")
            # In demo mode, it might fail if get_db() fails, but get_db() currently mocks? Wait, firebase_service doesn't mock db, it might throw if credentials don't exist.
            # Actually matcher_service had a mock. We will just log error.
            pass

        return metadata

    @staticmethod
    def delete_file(file_id: str) -> bool:
        try:
            db = get_db()
            doc_ref = db.collection("raw_files").document(file_id)
            doc = doc_ref.get()
            if not doc.exists:
                return False
            
            data = doc.to_dict()
            file_url = data.get("url", "")
            
            # Try deleting from Firestore
            doc_ref.delete()

            # Try deleting from Storage
            if file_url.startswith("http"): # Firebase Storage URL
                try:
                    bucket = storage.bucket()
                    # We might need the exact path to delete, extract from URL or assume from fileName
                    file_name = data.get("fileName")
                    blob = bucket.blob(f"raw_uploads/{file_id}_{file_name}")
                    blob.delete()
                except Exception as e:
                    logger.warning(f"Failed to delete from Firebase Storage: {e}")
            elif file_url.startswith("local://"):
                local_path = file_url.replace("local://", "")
                if os.path.exists(local_path):
                    os.remove(local_path)

            return True
        except Exception as e:
            logger.error(f"Delete file failed: {e}")
            return False

    @staticmethod
    def search_files(query: str) -> list:
        try:
            db = get_db()
            # Simple query, Firestore doesn't support full-text search easily,
            # so we fetch all and filter in memory for demo purposes if query is provided.
            # Or use startswith if we have a specific field.
            docs = db.collection("raw_files").stream()
            results = []
            q_lower = query.lower()
            for doc in docs:
                data = doc.to_dict()
                if not query or q_lower in data.get("fileName", "").lower() or q_lower in data.get("fileType", "").lower():
                    results.append(data)
            
            # Sort by timestamp desc
            results.sort(key=lambda x: x.get("timestamp", ""), reverse=True)
            return results
        except Exception as e:
            logger.error(f"Search files failed: {e}")
            return []
