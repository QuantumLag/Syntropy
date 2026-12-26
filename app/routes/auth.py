import hmac
import ipaddress
import threading
from datetime import datetime, timezone
from typing import Literal

from fastapi import APIRouter, Depends, HTTPException, Request
from pydantic import BaseModel, Field

from app.services import activity, auth, organisation, passwords, staff
from app.services import volunteer_accounts as accounts
from app.services.auth import Principal, client_ip, current_user, throttle
from app.services.firebase_service import demo_enabled, get_db, pinned_workspace

router = APIRouter(prefix="/auth", tags=["auth"])
_password_lock = threading.Lock()
_WINDOW = 300


class LoginRequest(BaseModel):
    username: str = Field(max_length=200)
    password: str = Field(max_length=200)


def _staff_session(s: dict) -> dict:
    with pinned_workspace("live"):
        return {"role": "coordinator", "workspace": "live", "staff": staff.public(s),
                "token": auth.create_token("coordinator", s["id"], int(s.get("session_version") or 0))}


def _volunteer_session(v: dict, ws: str) -> dict:
    with pinned_workspace(ws):
        return {"role": "volunteer", "workspace": ws, "volunteer": accounts.public(v),
                "token": auth.create_token("volunteer", v["id"], int(v.get("session_version") or 0))}


def _demo_coordinator() -> dict:
    with pinned_workspace("demo"):
        return {"role": "coordinator", "workspace": "demo", "token": auth.create_token("coordinator", "demo"),
                "staff": {"id": "demo", "name": "Demo coordinator", "username": "coordinator", "admin": False}}


def _find_volunteer(ws: str, username: str) -> dict | None:
    with pinned_workspace(ws):
        for d in get_db().collection("volunteers").stream():
            v = d.to_dict() or {}
            if (v.get("username") or "").lower() == username:
                return {**v, "id": d.id}
    return None


@router.post("/login")
def login(body: LoginRequest, request: Request):
    """One sign-in for everyone; the account decides which app you get."""
    username, ip = body.username.strip().lower(), client_ip(request)
    account_key, ip_key = f"login:{ip}:{username}", f"login:{ip}"
    throttle(account_key, 8, _WINDOW, record=False)
    throttle(ip_key, 40, _WINDOW, record=False)

    s = staff.by_username(username)
    if s and passwords.check_password(body.password, s["password_hash"]):
        staff.update(s["id"], {"last_sign_in": datetime.now(timezone.utc).isoformat()})
        with pinned_workspace("live"):
            activity.log("Signed in", who=s["name"])
        return _staff_session(s)
    v = _find_volunteer("live", username) if username else None
    if v and passwords.check_password(body.password, v.get("password_hash") or ""):
        return _volunteer_session(v, "live")

    if demo_enabled():
        same = lambda expected: hmac.compare_digest(body.password.encode(), expected.encode())
        if username == "coordinator" and same(auth.DEMO_COORDINATOR_PASSWORD):
            return _demo_coordinator()
        v = _find_volunteer("demo", username) if username else None
        if v and (passwords.check_password(body.password, v["password_hash"]) if v.get("password_hash")
                  else same(auth.DEMO_VOLUNTEER_PASSWORD)):
            return _volunteer_session(v, "demo")

    throttle(account_key, 8, _WINDOW)
    throttle(ip_key, 40, _WINDOW)
    raise HTTPException(status_code=401, detail="Wrong username or password.")


class DemoRequest(BaseModel):
    role: Literal["coordinator", "volunteer"] = "coordinator"


@router.post("/demo")
def demo(body: DemoRequest, request: Request):
    """Sample data for anyone to try. It has no connection to real data."""
    if not demo_enabled():
        raise HTTPException(status_code=404, detail="The demo is turned off on this server.")
    throttle(f"demo:{client_ip(request)}", 60, _WINDOW)
    if body.role == "coordinator":
        return _demo_coordinator()
    v = _find_volunteer("demo", "rahul")
    if v is None:
        raise HTTPException(status_code=404, detail="The demo volunteer was removed. Reset the demo data.")
    return _volunteer_session(v, "demo")


# -- First-time setup ---------------------------------------------------------
def code_required(request: Request) -> bool:
    """Not needed on the server itself. Requests passed on by a proxy or tunnel don't count."""
    origin = request.headers.get("origin")
    if origin and origin.split("://")[-1] != request.headers.get("host"):
        return True  # some other website open in this computer's browser
    if any(h in request.headers for h in ("x-forwarded-for", "forwarded", "cf-connecting-ip")):
        return True
    if request.url.hostname not in ("localhost", "127.0.0.1", "::1"):
        return True
    try:
        return not ipaddress.ip_address(client_ip(request)).is_loopback
    except ValueError:
        return True


class SetupRequest(BaseModel):
    organisation: str = Field(min_length=1, max_length=120)
    name: str = Field(min_length=1, max_length=120)
    username: str = Field(max_length=40)
    password: str = Field(max_length=200)
    code: str = Field("", max_length=20)


@router.post("/setup")
def setup(body: SetupRequest, request: Request):
    """Creates the first admin. Only works while there are no accounts."""
    if not staff.needs_setup():
        raise HTTPException(status_code=409, detail="This server is already set up. Sign in instead.")
    if code_required(request):
        throttle(f"setup:{client_ip(request)}", 10, 3600)
        if not hmac.compare_digest(body.code.strip().encode(), staff.setup_code().encode()):
            raise HTTPException(status_code=403, detail="Wrong setup code. It's shown in the server's window and log.")
    s = staff.create_first(body.name, body.username, body.password)
    staff.update(s["id"], {"last_sign_in": datetime.now(timezone.utc).isoformat()})
    with pinned_workspace("live"):
        organisation.save({"name": " ".join(body.organisation.split())})
        activity.log("Set up the server", body.organisation, who=s["name"])
    return _staff_session(s)


# -- Your own account ----------------------------------------------------------
class PasswordRequest(BaseModel):
    current: str = Field(max_length=200)
    new: str = Field(max_length=200)


@router.post("/password")
def change_password(body: PasswordRequest, user: Principal = Depends(current_user)):
    """Signs you out on every other device."""
    if user.workspace == "demo":
        raise HTTPException(status_code=403, detail="Demo accounts are shared, so their passwords can't be changed.")
    throttle(f"password:{user.sub}", 10, _WINDOW)
    with _password_lock:
        if user.is_coordinator:
            account = staff.or_404(user.sub)
        else:
            ref = get_db().collection("volunteers").document(user.sub)
            account = {**(ref.get().to_dict() or {}), "id": user.sub}
        if not passwords.check_password(body.current, account.get("password_hash") or ""):
            raise HTTPException(status_code=400, detail="Your current password isn't right.")
        passwords.check_strength(body.new, account.get("username") or "")
        activity.log("Changed their password")
        if user.is_coordinator:
            return _staff_session(staff.set_password(account, body.new))
        changes = {"password_hash": passwords.hash_password(body.new),
                   "session_version": int(account.get("session_version") or 0) + 1}
        ref.update(changes)
        return _volunteer_session({**account, **changes}, "live")
