"""
Sign-in and signed tokens.

Phones reach this API over Wi-Fi or a public tunnel, so every endpoint that touches
data requires a token from POST /auth/login. Tokens are HMAC-signed and last 30 days,
so a volunteer who is out of coverage for a week can still sync when they get back.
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
from pathlib import Path

from fastapi import Depends, Header, HTTPException

_SECRET_FILE = Path(__file__).resolve().parents[2] / "data" / "app_secret"
TOKEN_TTL_SECONDS = 30 * 24 * 3600
FILE_LINK_TTL_SECONDS = 12 * 3600

DEMO_COORDINATOR_PASSWORD = "syntropy2024"
DEMO_VOLUNTEER_PASSWORD = "field2024"


def coordinator_username() -> str:
    return os.getenv("COORDINATOR_USERNAME") or "coordinator"


def coordinator_password() -> str:
    return os.getenv("COORDINATOR_PASSWORD") or DEMO_COORDINATOR_PASSWORD


def volunteer_password() -> str:
    return os.getenv("VOLUNTEER_PASSWORD") or DEMO_VOLUNTEER_PASSWORD


def using_demo_passwords() -> bool:
    return (
        coordinator_password() == DEMO_COORDINATOR_PASSWORD
        or volunteer_password() == DEMO_VOLUNTEER_PASSWORD
    )


def _load_secret() -> bytes:
    env = os.getenv("APP_SECRET")
    if env:
        return env.encode()
    if not _SECRET_FILE.exists():
        _SECRET_FILE.parent.mkdir(parents=True, exist_ok=True)
        _SECRET_FILE.write_text(secrets.token_hex(32), encoding="utf-8")
    return _SECRET_FILE.read_text(encoding="utf-8").strip().encode()


_secret: bytes | None = None


def _sign(message: str) -> str:
    global _secret
    if _secret is None:
        _secret = _load_secret()
    return hmac.new(_secret, message.encode(), hashlib.sha256).hexdigest()


def create_token(role: str, subject: str) -> str:
    payload = {"role": role, "sub": subject, "exp": int(time.time()) + TOKEN_TTL_SECONDS}
    body = base64.urlsafe_b64encode(json.dumps(payload).encode()).decode().rstrip("=")
    return f"{body}.{_sign('token:' + body)}"


@dataclass
class Principal:
    role: str  # "coordinator" | "volunteer"
    sub: str

    @property
    def is_coordinator(self) -> bool:
        return self.role == "coordinator"

    def can_act_as(self, volunteer_id: str) -> bool:
        return self.is_coordinator or self.sub == volunteer_id


def _parse(token: str) -> Principal | None:
    body, _, sig = token.partition(".")
    if not body or not hmac.compare_digest(sig.encode(), _sign("token:" + body).encode()):
        return None
    try:
        p = json.loads(base64.urlsafe_b64decode(body + "=" * (-len(body) % 4)))
    except ValueError:
        return None
    if p.get("exp", 0) < time.time():
        return None
    return Principal(role=p["role"], sub=p["sub"])


def current_user(authorization: str = Header("")) -> Principal:
    scheme, _, token = authorization.partition(" ")
    user = _parse(token) if scheme.lower() == "bearer" else None
    if user is None:
        raise HTTPException(status_code=401, detail="Your session has expired. Please sign in again.")
    return user


def require_coordinator(user: Principal = Depends(current_user)) -> Principal:
    if not user.is_coordinator:
        raise HTTPException(status_code=403, detail="Only coordinators can do this.")
    return user


def require_self(volunteer_id: str, user: Principal = Depends(current_user)) -> Principal:
    """For routes with a {volunteer_id} path parameter."""
    if not user.can_act_as(volunteer_id):
        raise HTTPException(status_code=403, detail="You can only access your own account.")
    return user


# -- Signed file links ----------------------------------------------------
# A browser tab can't send an Authorization header, so vault links carry a signature
# for that one file instead of the user's token.
def sign_file_url(file_id: str) -> str:
    exp = int(time.time()) + FILE_LINK_TTL_SECONDS
    return f"/files/{file_id}/download?exp={exp}&sig={_sign(f'file:{file_id}:{exp}')}"


def verify_file_link(file_id: str, exp: int, sig: str) -> bool:
    return exp > time.time() and hmac.compare_digest(
        sig.encode(), _sign(f"file:{file_id}:{exp}").encode()
    )


# -- Sign-in throttling ----------------------------------------------------
_MAX_FAILURES = 8
_WINDOW_SECONDS = 300
_failures: dict[str, list[float]] = {}
_failures_lock = threading.Lock()


def check_throttle(key: str) -> None:
    with _failures_lock:
        recent = [t for t in _failures.get(key, []) if t > time.time() - _WINDOW_SECONDS]
        _failures[key] = recent
        if len(recent) >= _MAX_FAILURES:
            raise HTTPException(status_code=429, detail="Too many attempts. Try again in a few minutes.")


def record_failure(key: str) -> None:
    with _failures_lock:
        _failures.setdefault(key, []).append(time.time())
