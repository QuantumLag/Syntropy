"""Who changed what, so an organisation can answer "who did this?"."""

import logging
import uuid
from contextvars import ContextVar
from datetime import datetime, timezone

from app.services.firebase_service import get_db

logger = logging.getLogger(__name__)
actor: ContextVar[dict | None] = ContextVar("actor", default=None)


def log(action: str, target: str = "", *, who: str | None = None) -> None:
    a = actor.get() or {}
    now = datetime.now(timezone.utc).isoformat()
    try:
        get_db().collection("activity").document(f"{now}-{uuid.uuid4().hex[:6]}").set({
            "at": now, "who": who or a.get("name") or "System", "who_id": a.get("id"),
            "action": action, "target": str(target or "")[:200],
        })
    except Exception:
        logger.exception("Could not record activity: %s", action)


def recent(limit: int = 100) -> list[dict]:
    entries = [d.to_dict() or {} for d in get_db().collection("activity").stream()]
    return sorted(entries, key=lambda e: e.get("at") or "", reverse=True)[:limit]
