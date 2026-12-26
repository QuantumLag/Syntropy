import sys
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))


@pytest.fixture
def client(tmp_path, monkeypatch):
    """The real app on a throwaway datastore, with AI off (keyword scoring)."""
    from fastapi.testclient import TestClient

    from app.services import ai_services, auth, firebase_service, storage_service

    monkeypatch.setenv("FIREBASE_KEY_PATH", str(tmp_path / "none.json"))
    monkeypatch.setattr(firebase_service, "_LOCAL_DB_PATH", tmp_path / "db.json")
    monkeypatch.setattr(firebase_service, "_db", None)
    monkeypatch.setattr(storage_service, "LOCAL_UPLOAD_DIR", tmp_path / "raw")
    monkeypatch.setattr(auth, "_secret", b"test-secret")
    monkeypatch.setattr(auth, "_failures", {})
    monkeypatch.delenv("COORDINATOR_PASSWORD", raising=False)
    monkeypatch.delenv("VOLUNTEER_PASSWORD", raising=False)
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
