import logging
import firebase_admin
from firebase_admin import credentials, firestore

logger = logging.getLogger(__name__)

_db = None  # initialized lazily via initialize_firebase()

def initialize_firebase(key_path: str = "firebase_key.json") -> None:
    """Initialize the Firebase Admin SDK (idempotent – safe to call multiple times)."""
    global _db
    try:
        if not firebase_admin._apps:
            cred = credentials.Certificate(key_path)
            firebase_admin.initialize_app(cred)
        _db = firestore.client()
        logger.info("Firebase Admin SDK initialized successfully.")
    except Exception as e:
        logger.error(f"Failed to initialize Firebase: {e}")
        raise

def get_db():
    """Returns the initialized firestore db, ensuring it exists."""
    global _db
    if _db is None:
        initialize_firebase()
    
    if _db is None:
        error_msg = "Firestore database client is None after initialization attempt."
        logger.error(error_msg)
        raise RuntimeError(error_msg)
        
    return _db