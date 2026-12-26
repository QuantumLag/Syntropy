"""The organisation's name and the area it works in."""

from app.services.firebase_service import get_db, workspace
from app.services.matcher_service import _haversine_km

BENGALURU = {"area": "Bengaluru", "latitude": 12.9716, "longitude": 77.5946, "radius_km": 40}


def get() -> dict:
    doc = get_db().collection("settings").document("organisation").get()
    default = {"name": "Demo organisation" if workspace() == "demo" else "", **BENGALURU}
    return {**default, **((doc.to_dict() or {}) if doc.exists else {})}


def save(changes: dict) -> dict:
    org = {**get(), **changes}
    get_db().collection("settings").document("organisation").set(org)
    return org


def outside(org: dict, latitude, longitude) -> bool:
    """A radius of 0 means the organisation works anywhere."""
    if not org["radius_km"] or latitude is None or longitude is None:
        return False
    return _haversine_km(org["latitude"], org["longitude"], latitude, longitude) > org["radius_km"]
