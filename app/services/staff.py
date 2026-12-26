"""
Coordinator accounts for real data. The first one is made on the setup screen (or from
COORDINATOR_USERNAME/COORDINATOR_PASSWORD on a hosted server); admins add the rest.
"""

import os
import re
import secrets
import threading
import uuid
from datetime import datetime, timezone

from fastapi import HTTPException

from app.services import passwords
from app.services.firebase_service import data_dir, get_db, pinned_workspace

_lock = threading.RLock()
_has_staff = False
_USERNAME = re.compile(r"^[a-z0-9][a-z0-9._-]{1,39}$")


def _collection():
    with pinned_workspace("live"):
        return get_db().collection("staff")


def all_staff() -> list[dict]:
    return sorted(({**(d.to_dict() or {}), "id": d.id} for d in _collection().stream()),
                  key=lambda s: (s.get("name") or "").lower())


def public(s: dict) -> dict:
    return {k: s.get(k) for k in ("id", "name", "username", "admin", "created_at", "last_sign_in")}


def usernames() -> set[str]:
    return {s["username"] for s in all_staff()}


def get(staff_id: str) -> dict | None:
    doc = _collection().document(staff_id).get()
    return {**(doc.to_dict() or {}), "id": staff_id} if doc.exists else None


def by_username(username: str) -> dict | None:
    return next((s for s in all_staff() if s["username"] == username), None)


def or_404(staff_id: str) -> dict:
    s = get(staff_id)
    if s is None:
        raise HTTPException(status_code=404, detail="Account not found.")
    return s


def update(staff_id: str, changes: dict) -> None:
    _collection().document(staff_id).update(changes)


def needs_setup() -> bool:
    global _has_staff
    if not _has_staff:
        _has_staff = next(iter(_collection().stream()), None) is not None
    return not _has_staff


def create(name: str, username: str, password: str, admin: bool) -> dict:
    name, username = " ".join(name.split())[:120], username.strip().lower()
    if not name:
        raise HTTPException(status_code=400, detail="Enter a name.")
    if not _USERNAME.match(username):
        raise HTTPException(status_code=400, detail="Usernames use 2 to 40 letters, numbers, dots or dashes.")
    passwords.check_strength(password, username)
    with _lock, pinned_workspace("live"):
        volunteers = {(d.to_dict() or {}).get("username") for d in get_db().collection("volunteers").stream()}
        if username in usernames() | volunteers:
            raise HTTPException(status_code=409, detail="That username is taken.")
        s = {"name": name, "username": username, "admin": admin, "session_version": 1,
             "password_hash": passwords.hash_password(password),
             "created_at": datetime.now(timezone.utc).isoformat(), "last_sign_in": None}
        sid = f"s-{uuid.uuid4().hex[:12]}"
        _collection().document(sid).set(s)
    return {**s, "id": sid}


def create_first(name: str, username: str, password: str) -> dict:
    with _lock:
        if not needs_setup():
            raise HTTPException(status_code=409, detail="This server is already set up. Sign in instead.")
        s = create(name, username, password, admin=True)
        (data_dir() / "setup_code").unlink(missing_ok=True)
        return s


def set_password(s: dict, password: str) -> dict:
    """Signs the person out everywhere."""
    changes = {"password_hash": passwords.hash_password(password),
               "session_version": int(s.get("session_version") or 0) + 1}
    update(s["id"], changes)
    return {**s, **changes}


def require_another_admin(s: dict) -> None:
    if s.get("admin") and sum(bool(x.get("admin")) for x in all_staff()) < 2:
        raise HTTPException(status_code=409, detail="This is the only admin. Make someone else an admin first.")


def remove(staff_id: str) -> dict:
    with _lock:
        s = or_404(staff_id)
        require_another_admin(s)
        _collection().document(staff_id).delete()
        return s


def setup_code() -> str:
    """Proves that whoever sets up the server from another device can also see the server itself."""
    f = data_dir() / "setup_code"
    if not f.exists():
        f.parent.mkdir(parents=True, exist_ok=True)
        f.write_text("".join(secrets.choice("0123456789") for _ in range(8)), encoding="utf-8")
    return f.read_text(encoding="utf-8").strip()


def create_from_environment() -> None:
    password = os.getenv("COORDINATOR_PASSWORD") or ""
    if password and needs_setup():
        create_first("Coordinator", os.getenv("COORDINATOR_USERNAME") or "coordinator", password)
