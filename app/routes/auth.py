import hmac

from fastapi import APIRouter, HTTPException, Request
from pydantic import BaseModel

from app.services import auth
from app.services.firebase_service import get_db

router = APIRouter(prefix="/auth", tags=["auth"])


class LoginRequest(BaseModel):
    username: str
    password: str


@router.post("/login")
def login(body: LoginRequest, request: Request):
    """One sign-in for everyone; the account decides which app you get."""
    username = body.username.strip().lower()
    key = f"{request.client.host if request.client else '?'}:{username}"
    auth.check_throttle(key)

    def matches(expected: str) -> bool:
        return hmac.compare_digest(body.password.encode(), expected.encode())

    if username == auth.coordinator_username().lower():
        if matches(auth.coordinator_password()):
            return {"role": "coordinator", "token": auth.create_token("coordinator", username)}
    elif matches(auth.volunteer_password()):
        for d in get_db().collection("volunteers").stream():
            v = d.to_dict() or {}
            if username and (v.get("username") or "").lower() == username:
                return {
                    "role": "volunteer",
                    "token": auth.create_token("volunteer", d.id),
                    "volunteer": {**v, "id": d.id},
                }
    auth.record_failure(key)
    raise HTTPException(status_code=401, detail="Wrong username or password.")
