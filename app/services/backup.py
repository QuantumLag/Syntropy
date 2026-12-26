"""Copies of the real data: automatic daily ones on the server, and a full download."""

import logging
import os
import shutil
import sqlite3
import tempfile
import time
import zipfile
from datetime import datetime
from pathlib import Path

from fastapi import HTTPException

from app.services import firebase_service, storage_service

logger = logging.getLogger(__name__)
KEEP_DAILY = 14


def supported() -> bool:
    return firebase_service._open("live")[1] == "local"


def require_supported() -> None:
    if not supported():
        raise HTTPException(status_code=409, detail="Your data is in Firestore. Use Google Cloud's own backups for it.")


def zip_name() -> str:
    return f"syntropy-backup-{datetime.now():%Y-%m-%d-%H%M}.zip"


def write_zip(path: Path) -> Path:
    """The database and every file that belongs to a real report."""
    with firebase_service.pinned_workspace("live"), tempfile.TemporaryDirectory() as tmp:
        store = firebase_service.get_db()
        copy = Path(tmp) / "live.db"
        store.backup_to(copy)
        with zipfile.ZipFile(path, "w", zipfile.ZIP_DEFLATED) as z:
            z.write(copy, "live.db")
            for d in store.collection("raw_files").stream():
                f = storage_service.local_path(d.to_dict() or {})
                if f:
                    z.write(f, f"files/{f.name}")
    return path


def daily() -> None:
    """Keeps the last two weeks. These protect against mistakes, not against losing the disk."""
    if not supported():
        return
    folder = firebase_service.data_dir() / "backups"
    folder.mkdir(parents=True, exist_ok=True)
    today = folder / f"live-{datetime.now():%Y-%m-%d}.db"
    if today.exists():
        return
    partial = today.with_suffix(".partial")
    partial.unlink(missing_ok=True)
    firebase_service._open("live")[0].backup_to(partial)
    os.replace(partial, today)
    for old in sorted(folder.glob("live-????-??-??.db"))[:-KEEP_DAILY]:
        old.unlink(missing_ok=True)
    logger.info("Saved daily backup %s", today.name)


def _check(db: Path) -> None:
    con = sqlite3.connect(db)
    try:
        if con.execute("PRAGMA quick_check").fetchone()[0] != "ok":
            raise ValueError
        con.execute("SELECT COUNT(*) FROM docs").fetchone()
    except (sqlite3.DatabaseError, ValueError):
        raise SystemExit("That isn't a working Syntropy backup. Nothing was changed.")
    finally:
        con.close()


def restore(source: Path) -> None:
    """Replaces the real data. The current database is kept beside it. Run with the server stopped."""
    live = firebase_service.data_dir() / "live.db"
    live.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        db = Path(tmp) / "live.db"
        if zipfile.is_zipfile(source):
            with zipfile.ZipFile(source) as z:
                if "live.db" not in z.namelist():
                    raise SystemExit("That isn't a Syntropy backup. Nothing was changed.")
                db.write_bytes(z.read("live.db"))
                _check(db)
                storage_service.LOCAL_UPLOAD_DIR.mkdir(parents=True, exist_ok=True)
                for info in z.infolist():
                    name = Path(info.filename).name
                    if info.filename == f"files/{name}" and name:
                        (storage_service.LOCAL_UPLOAD_DIR / name).write_bytes(z.read(info))
        else:
            shutil.copy(source, db)
            _check(db)
        if live.exists():
            os.replace(live, live.with_name(f"live.before-restore-{int(time.time())}.db"))
        shutil.copy(db, live)
