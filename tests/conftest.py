import sys
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))


# Stands in for the online place lookup.
PLACES = {
    "rishikesh, uttarakhand": [{"lat": "30.0869", "lon": "78.2676", "addresstype": "city",
                               "display_name": "Rishikesh, Dehradun, Uttarakhand, India"}],
    "hebbal, bengaluru": [{"lat": "13.0354", "lon": "77.5988", "addresstype": "suburb",
                          "display_name": "Hebbal, Bengaluru, India"}],
    "karnataka": [{"lat": "14.5", "lon": "75.7", "addresstype": "state", "display_name": "Karnataka, India"}],
    "amreli, gujarat": [{"name": "Amreli", "lat": "21.41", "lon": "71.24", "addresstype": "state_district",
                         "importance": 0.48, "boundingbox": ["20.79", "22.04", "70.73", "71.67"]}],
    "amreli, gujarat (towns)": [{"name": "Amreli", "lat": "21.60", "lon": "71.21", "addresstype": "city"}],
    "amreli district": [{"name": "Amreli", "lat": "21.41", "lon": "71.24", "addresstype": "state_district",
                         "boundingbox": ["20.79", "22.04", "70.73", "71.67"]}],
    "amreli district (towns)": [{"name": "Amreli", "lat": "21.60", "lon": "71.21", "addresstype": "city"}],
    "sector 14": [{"lat": "28.60", "lon": "77.03", "addresstype": "suburb", "importance": 0.2},
                  {"lat": "30.69", "lon": "76.78", "addresstype": "suburb", "importance": 0.19}],
}


@pytest.fixture
def client(tmp_path, monkeypatch):
    """The real app on a throwaway datastore, with AI off (keyword scoring)."""
    from fastapi.testclient import TestClient

    from app.services import ai_services, auth, firebase_service, geocode, staff, storage_service

    monkeypatch.setenv("FIREBASE_KEY_PATH", str(tmp_path / "none.json"))
    monkeypatch.setattr(firebase_service, "_DATA_DIR", tmp_path / "data")
    monkeypatch.setattr(firebase_service, "_stores", {})
    monkeypatch.setattr(staff, "_has_staff", False)
    monkeypatch.delenv("DEMO_MODE", raising=False)
    monkeypatch.setattr(geocode, "_search", lambda q, towns_only=False, near=None: PLACES.get(q.lower() + (" (towns)" if towns_only else ""), []))
    monkeypatch.setattr(geocode, "_cache", {})
    monkeypatch.setattr(geocode, "_retry_at", 0.0)
    monkeypatch.setattr(storage_service, "LOCAL_UPLOAD_DIR", tmp_path / "raw")
    monkeypatch.setattr(auth, "_secret", b"test-secret")
    monkeypatch.setattr(auth, "_events", {})
    monkeypatch.delenv("COORDINATOR_PASSWORD", raising=False)
    if hasattr(ai_services, "GEMINI_API_KEY"):
        monkeypatch.setattr(ai_services, "GEMINI_API_KEY", None)
    from app.main import app

    with TestClient(app) as c:
        yield c


@pytest.fixture
def login(client):
    def _login(username, password="field2024"):
        r = client.post("/auth/login", json={"username": username, "password": password})
        assert r.status_code == 200, r.text
        return {"Authorization": f"Bearer {r.json()['token']}"}

    return _login


@pytest.fixture
def coordinator(login):
    return login("coordinator", "syntropy2024")


@pytest.fixture
def live(client):
    """The first admin of a newly set up server, working on real data."""
    from app.services import staff

    r = client.post("/auth/setup", json={"organisation": "Test NGO", "name": "Anita Admin", "username": "anita",
                                         "password": "correct-horse", "code": staff.setup_code()})
    assert r.status_code == 200, r.text
    return {"Authorization": f"Bearer {r.json()['token']}"}
