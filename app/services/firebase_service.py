import logging
import os
from datetime import datetime, timedelta, timezone
from pathlib import Path

logger = logging.getLogger(__name__)

_PROJECT_ROOT = Path(__file__).resolve().parents[2]
_DEFAULT_KEY_PATH = _PROJECT_ROOT / "firebase_key.json"
_LOCAL_DB_PATH = _PROJECT_ROOT / "data" / "local_db.json"

_db = None  # initialized lazily via initialize_firebase()
_backend = "uninitialized"  # "firestore" | "local"


def backend_name() -> str:
    return _backend


def initialize_firebase(key_path: str | os.PathLike | None = None) -> None:
    """
    Initialize the datastore (idempotent).

    Uses Firebase Firestore when a service-account key is available
    (FIREBASE_KEY_PATH env var or ./firebase_key.json). Otherwise falls back to a
    local JSON store in ./data/local_db.json so the app works out of the box.
    """
    global _db, _backend
    if _db is not None:
        return

    key = Path(key_path or os.getenv("FIREBASE_KEY_PATH") or _DEFAULT_KEY_PATH)
    if key.exists():
        try:
            import firebase_admin
            from firebase_admin import credentials, firestore

            if not firebase_admin._apps:
                options = {}
                bucket = os.getenv("FIREBASE_STORAGE_BUCKET")
                if bucket:
                    options["storageBucket"] = bucket
                firebase_admin.initialize_app(credentials.Certificate(str(key)), options or None)
            _db = firestore.client()
            _backend = "firestore"
            logger.info("Firebase Firestore initialized from %s", key)
            return
        except Exception as e:
            logger.error("Failed to initialize Firebase (%s). Falling back to local store.", e)

    from app.services.local_store import LocalStore

    _db = LocalStore(_LOCAL_DB_PATH)
    _backend = "local"
    logger.warning(
        "firebase_key.json not found — using local JSON datastore at %s", _LOCAL_DB_PATH
    )
    if _db.is_empty():
        _seed_demo_data(_db)


def _seed_demo_data(db) -> None:
    """Populate an empty local store with the demo dataset."""
    from app.services.demo_seed import apply_seed

    with db.batch():
        counts = apply_seed(db)
    logger.info("Seeded local store with demo data: %s", counts)


def reset_demo_data() -> dict:
    """Wipe reports, volunteers and the vault, then re-seed the demo dataset."""
    from app.services.demo_seed import apply_seed

    db = get_db()
    if _backend == "local":
        with db.batch():
            return apply_seed(db, wipe=True)
    return apply_seed(db, wipe=True)


def get_db():
    """Returns the initialized datastore client, ensuring it exists."""
    if _db is None:
        initialize_firebase()
    if _db is None:
        raise RuntimeError("Datastore client is None after initialization attempt.")
    return _db
