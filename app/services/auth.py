"""
Sign-in and signed tokens.

Phones reach this API over Wi-Fi or the internet, so every endpoint that touches
data requires a token from /auth. Tokens are HMAC-signed and last 30 days, so a
volunteer who is out of coverage for a week can still sync when they get back. A token
also says whether it is for real or demo data, and stops working when the account is
removed or its password changes.
"""

import base64
import hashlib
import hmac
import json
import os
import secrets
import threading
import time
from dataclasses import dataclass

from fastapi import Depends, HTTPException, Request

from app.services import staff
from app.services.firebase_service import data_dir, demo_enabled, get_db, pinned_workspace, workspace

TOKEN_TTL_SECONDS = 30 * 24 * 3600
FILE_LINK_TTL_SECONDS = 12 * 3600
EXPORT_LINK_TTL_SECONDS = 5 * 60

DEMO_COORDINATOR_PASSWORD = "syntropy2024"
DEMO_VOLUNTEER_PASSWORD = "field2024"


def _load_secret() -> bytes:
    env = os.getenv("APP_SECRET")
    if env:
        return env.encode()
    f = data_dir() / "app_secret"
    if not f.exists():
        f.parent.mkdir(parents=True, exist_ok=True)
        f.write_text(secrets.token_hex(32), encoding="utf-8")
    return f.read_text(encoding="utf-8").strip().encode()


_secret: bytes | None = None


def _sign(message: str) -> str:
    global _secret
    if _secret is None:
        _secret = _load_secret()
    return hmac.new(_secret, message.encode(), hashlib.sha256).hexdigest()


def create_token(role: str, subject: str, version: int = 0) -> str:
    payload = {
        "role": role, "sub": subject, "exp": int(time.time()) + TOKEN_TTL_SECONDS,
        "ws": workspace(), "ver": version,
    }
    body = base64.urlsafe_b64encode(json.dumps(payload).encode()).decode().rstrip("=")
    return f"{body}.{_sign('token:' + body)}"


@dataclass
class Principal:
    role: str  # "coordinator" | "volunteer"
    sub: str
    workspace: str = "live"
    name: str = ""
    admin: bool = False  # manages staff, backups and the organisation's settings

    @property
    def is_coordinator(self) -> bool:
        return self.role == "coordinator"

    def can_act_as(self, volunteer_id: str) -> bool:
        return self.is_coordinator or self.sub == volunteer_id


def parse_token(token: str) -> Principal | None:
    """Who this is, or None when the token is forged, expired or no longer valid."""
    body, _, sig = token.partition(".")
    if not body or not hmac.compare_digest(sig.encode(), _sign("token:" + body).encode()):
        return None
    try:
        p = json.loads(base64.urlsafe_b64decode(body + "=" * (-len(body) % 4)))
    except ValueError:
        return None
    ws, role, sub = p.get("ws", "demo"), p.get("role"), p.get("sub") or ""
    if p.get("exp", 0) < time.time() or (ws == "demo" and not demo_enabled()):
        return None
    if role == "coordinator":
        if ws == "demo":
            return Principal(role, sub, ws, "Demo coordinator")
        account = staff.get(sub)
    elif role == "volunteer":
        with pinned_workspace(ws):
            doc = get_db().collection("volunteers").document(sub).get()
        account = (doc.to_dict() or {}) if doc.exists else None
    else:
        return None
    if account is None or int(account.get("session_version") or 0) != p.get("ver", 0):
        return None
    return Principal(role, sub, ws, account.get("name") or "", role == "coordinator" and bool(account.get("admin")))


def current_user(request: Request) -> Principal:
    # The request middleware has already read the token (see app/middleware.py).
    user = getattr(request.state, "user", None)
    if user is None:
        raise HTTPException(status_code=401, detail="Your session has expired. Please sign in again.")
    return user


def require_coordinator(user: Principal = Depends(current_user)) -> Principal:
    if not user.is_coordinator:
        raise HTTPException(status_code=403, detail="Only coordinators can do this.")
    return user


def require_admin(user: Principal = Depends(current_user)) -> Principal:
    if not user.admin:
        raise HTTPException(status_code=403, detail="Only admins can do this.")
    return user


def require_self(volunteer_id: str, user: Principal = Depends(current_user)) -> Principal:
    """For routes with a {volunteer_id} path parameter."""
    if not user.can_act_as(volunteer_id):
        raise HTTPException(status_code=403, detail="You can only access your own account.")
    return user


# -- Signed links ----------------------------------------------------------
# A browser tab can't send an Authorization header, so links carry a signature for
# that one file instead of the user's token.
def sign_file_url(file_id: str) -> str:
    exp, ws = int(time.time()) + FILE_LINK_TTL_SECONDS, workspace()
    return f"/files/{file_id}/download?ws={ws}&exp={exp}&sig={_sign(f'file:{ws}:{file_id}:{exp}')}"


def verify_file_link(file_id: str, ws: str, exp: int, sig: str) -> bool:
    return exp > time.time() and hmac.compare_digest(
        sig.encode(), _sign(f"file:{ws}:{file_id}:{exp}").encode()
    )


def sign_export_url(kind: str) -> str:
    exp, ws = int(time.time()) + EXPORT_LINK_TTL_SECONDS, workspace()
    return f"/exports/{kind}?ws={ws}&exp={exp}&sig={_sign(f'export:{ws}:{kind}:{exp}')}"


def verify_export_link(kind: str, ws: str, exp: int, sig: str) -> bool:
    return exp > time.time() and hmac.compare_digest(
        sig.encode(), _sign(f"export:{ws}:{kind}:{exp}").encode()
    )


# -- Throttling --------------------------------------------------------------
_events: dict[str, list[float]] = {}
_events_lock = threading.Lock()


def throttle(key: str, limit: int, window_seconds: int, *, record: bool = True) -> None:
    """429 once `limit` events happened under this key within the window."""
    now = time.time()
    with _events_lock:
        if len(_events) > 10_000:
            _events.clear()
        recent = [t for t in _events.get(key, []) if t > now - window_seconds]
        if len(recent) >= limit:
            _events[key] = recent
            raise HTTPException(status_code=429, detail="Too many attempts. Try again in a few minutes.")
        if record:
            recent.append(now)
        _events[key] = recent


def client_ip(request: Request) -> str:
    return request.client.host if request.client else "?"
