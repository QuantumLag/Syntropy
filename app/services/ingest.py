"""
Report ingestion shared by live uploads and imported field bundles.

Phones retry until the server confirms, so the same report can arrive twice (for
example when the connection drops after the upload but before the reply). Each
report carries a client_id; the second arrival returns the first one's result.
"""

import os
import re
import threading
from contextlib import contextmanager
from datetime import datetime, timezone

from fastapi import HTTPException

from app.routes.process import process_file
from app.services.firebase_service import get_db, pinned_workspace
from app.services.storage_service import StorageService

EXTENSION_TO_TYPE = {
    # Images
    ".jpg": "image", ".jpeg": "image", ".png": "image",
    ".gif": "image", ".bmp": "image", ".webp": "image",
    # Audio
    ".wav": "audio", ".mp3": "audio", ".ogg": "audio", ".flac": "audio",
    ".m4a": "audio", ".aac": "audio",
    # PDF
    ".pdf": "pdf",
    # Text
    ".txt": "text", ".csv": "text", ".md": "text",
}

MAX_UPLOAD_BYTES = 20 * 1024 * 1024  # Gemini inline-data limit
_CLIENT_ID = re.compile(r"^[A-Za-z0-9-]{8,64}$")


def _looks_right(data: bytes, file_type: str) -> bool:
    """Catches renamed and cut-off files before they reach the analysis."""
    if file_type == "image":
        return data[:3] == b"\xff\xd8\xff" or data[:8] == b"\x89PNG\r\n\x1a\n" or data[:4] == b"GIF8" \
            or data[:2] == b"BM" or (data[:4] == b"RIFF" and data[8:12] == b"WEBP")
    if file_type == "pdf":
        return b"%PDF" in data[:1024]
    return True


def valid_client_id(client_id: str | None) -> str | None:
    if not client_id:
        return None
    if not _CLIENT_ID.match(client_id):
        raise HTTPException(status_code=400, detail="Invalid client_id.")
    return client_id


def client_time(value: str | None) -> str:
    """When it happened in the field, not when it synced. Never in the future."""
    now = datetime.now(timezone.utc)
    try:
        t = datetime.fromisoformat((value or "").replace("Z", "+00:00"))
        if t.tzinfo is None:
            t = t.replace(tzinfo=timezone.utc)
    except ValueError:
        return now.isoformat()
    return min(t.astimezone(timezone.utc), now).isoformat()


_locks: dict[str, tuple[threading.Lock, int]] = {}
_locks_guard = threading.Lock()


@contextmanager
def _exclusive(key: str):
    """Serialize work on one client_id, so a retry waits for the original."""
    with _locks_guard:
        lock, users = _locks.get(key, (threading.Lock(), 0))
        _locks[key] = (lock, users + 1)
    try:
        with lock:
            yield
    finally:
        with _locks_guard:
            lock, users = _locks[key]
            if users <= 1:
                del _locks[key]
            else:
                _locks[key] = (lock, users - 1)


def ingest_report(
    data: bytes,
    filename: str,
    content_type: str | None = None,
    *,
    location: str = "",
    reported_by: str = "",
    notes: str = "",
    volunteer_id: str | None = None,
    client_id: str | None = None,
    captured_at: str | None = None,
    latitude: float | None = None,
    longitude: float | None = None,
) -> dict:
    filename = os.path.basename((filename or "").replace("\\", "/"))
    ext = os.path.splitext(filename)[1].lower()
    file_type = EXTENSION_TO_TYPE.get(ext)
    if file_type is None:
        raise HTTPException(
            status_code=400,
            detail=f"Unsupported file type: '{ext}'. Supported: images, audio, pdf, text.",
        )
    if not data:
        raise HTTPException(status_code=400, detail="Uploaded file is empty.")
    if len(data) > MAX_UPLOAD_BYTES:
        raise HTTPException(status_code=413, detail="File too large (max 20 MB).")
    if not _looks_right(data, file_type):
        raise HTTPException(status_code=400, detail=f"This file isn't a readable {file_type}. Try taking or saving it again.")
    client_id = valid_client_id(client_id)

    def run() -> dict:
        meta = StorageService.save_bytes(
            data, filename, content_type, reported_by or "Field worker", file_id=client_id
        )
        return process_file(
            meta["localPath"],
            file_type,
            source_file=filename,
            location=location.strip(),
            reported_by=reported_by.strip(),
            notes=notes.strip(),
            file_id=meta["id"],
            volunteer_id=volunteer_id,
            report_id=f"rep-{client_id}" if client_id else None,
            captured_at=client_time(captured_at),
            coordinates=(latitude, longitude) if latitude is not None and longitude is not None else None,
        )

    if not client_id:
        with pinned_workspace():
            return run()
    with pinned_workspace(), _exclusive(client_id):
        existing = get_db().collection("reports").document(f"rep-{client_id}").get()
        if existing.exists:
            rid = f"rep-{client_id}"
            return {**(existing.to_dict() or {}), "report_id": rid, "id": rid, "duplicate": True}
        return run()
