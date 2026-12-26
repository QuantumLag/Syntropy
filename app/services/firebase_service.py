"""
Datastore access, split into two workspaces that never mix:

  live  the organisation's real data, in Firestore when a key is configured,
        otherwise in data/live.db. Starts empty.
  demo  sample incidents and fictional volunteers, always in data/demo.db.

Which one a request uses is part of the person's sign-in, so someone can look at the
demo while everyone else keeps working on real data.
"""

import logging
import os
import threading
from contextlib import contextmanager
from contextvars import ContextVar
from pathlib import Path

import app.config  # noqa: F401  (loads .env before the settings below are read)

logger = logging.getLogger(__name__)

_PROJECT_ROOT = Path(__file__).resolve().parents[2]
_DEFAULT_KEY_PATH = _PROJECT_ROOT / "firebase_key.json"
_DATA_DIR = Path(os.getenv("DATA_DIR") or _PROJECT_ROOT / "data")

WORKSPACES = ("demo", "live")

_lock = threading.RLock()
_stores: dict[str, tuple] = {}  # workspace -> (client, "firestore" | "local")
_pinned: ContextVar[str | None] = ContextVar("workspace", default=None)


def _key_path() -> Path:
    return Path(os.getenv("FIREBASE_KEY_PATH") or _DEFAULT_KEY_PATH)


def data_dir() -> Path:
    return _DATA_DIR


def demo_enabled() -> bool:
    return (os.getenv("DEMO_MODE") or "on").strip().lower() not in ("off", "false", "0", "no")


def workspace() -> str:
    """The workspace this code should use. Real data unless a demo sign-in says otherwise."""
    return _pinned.get() or "live"


@contextmanager
def pinned_workspace(name: str | None = None):
    if name is not None and name not in WORKSPACES:
        raise ValueError(f"Unknown workspace: {name}")
    token = _pinned.set(name or workspace())
    try:
        yield
    finally:
        _pinned.reset(token)


def _open_firestore():
    key = _key_path()
    if not key.exists():
        return None
    import firebase_admin
    from firebase_admin import credentials, firestore

    if not firebase_admin._apps:
        bucket = os.getenv("FIREBASE_STORAGE_BUCKET")
        firebase_admin.initialize_app(
            credentials.Certificate(str(key)), {"storageBucket": bucket} if bucket else None
        )
    logger.info("Real data is stored in Firestore")
    return firestore.client()


def _open(name: str) -> tuple:
    with _lock:
        if name in _stores:
            return _stores[name]
        from app.services.local_store import LocalStore

        if name == "live":
            # A broken key must not silently send real reports to a different place.
            client = _open_firestore()
            entry = (client, "firestore") if client else (
                LocalStore(_DATA_DIR / "live.db", _DATA_DIR / "live_db.json"), "local")
        else:
            store = LocalStore(_DATA_DIR / "demo.db", _DATA_DIR / "local_db.json")
            if store.is_empty():
                _seed_demo_data(store)
            else:
                _drop_invented_coordinates(store)
            entry = (store, "local")
        _stores[name] = entry
        return entry


def _drop_invented_coordinates(store) -> None:
    """Older versions placed reports without a known location at a random point."""
    with store.batch():
        for doc in list(store.collection("reports").stream()):
            r = doc.to_dict() or {}
            if r.get("ai_mode") != "demo-seed" and r.get("latitude") is not None and not r.get("location_source"):
                doc.reference.update({"latitude": None, "longitude": None, "location_lookup": "pending"})


def initialize_firebase() -> None:
    """Open the datastores (idempotent), so a problem shows up at start and not in the field."""
    _open("live")
    if demo_enabled():
        _open("demo")


def close_stores() -> None:
    with _lock:
        for client, kind in _stores.values():
            if kind == "local":
                client.close()
        _stores.clear()


def backend_name() -> str:
    return _open(workspace())[1]


def get_db():
    return _open(workspace())[0]


def _seed_demo_data(db) -> None:
    from app.services.demo_seed import apply_seed

    with db.batch():
        counts = apply_seed(db)
    logger.info("Seeded demo data: %s", counts)


def reset_demo_data() -> dict:
    """Restore the demo workspace. Never touches real data."""
    from app.services.demo_seed import apply_seed

    db = _open("demo")[0]
    with db.batch():
        return apply_seed(db, wipe=True)
