"""Accounts, permissions, incident management, backups and protection."""

import io
import json
import zipfile

import pytest

from app.services import ai_services, backup, firebase_service, reanalysis, staff
from tests.test_real_data import add, report, sign_in


def headers(response):
    assert response.status_code == 200, response.text
    return {"Authorization": f"Bearer {response.json()['token']}"}


SETUP = {"organisation": "Test NGO", "name": "Anita", "username": "anita", "password": "correct-horse"}


# -- Setup and accounts ---------------------------------------------------------------
def test_setup_needs_the_code_unless_on_the_server_itself(client):
    assert client.get("/health").json()["needs_setup"]
    assert client.post("/auth/setup", json=SETUP).status_code == 403
    local = {"host": "localhost:8000"}
    # TestClient's address isn't a loopback one, so pretend it is.
    from app.routes import auth
    real, auth.client_ip = auth.client_ip, lambda r: "127.0.0.1"
    try:
        for proxied in ({"x-forwarded-for": "1.2.3.4"}, {"origin": "http://evil.example"}, {"host": "evil.example"}):
            assert client.post("/auth/setup", json=SETUP, headers={**local, **proxied}).status_code == 403, proxied
        assert client.post("/auth/setup", json={**SETUP, "password": "short"}, headers=local).status_code == 400
        assert client.post("/auth/setup", json={**SETUP, "password": "Syntropy2024"}, headers=local).status_code == 400
        assert client.post("/auth/setup", json=SETUP, headers=local).status_code == 200
        assert client.post("/auth/setup", json={**SETUP, "username": "b2"}, headers=local).status_code == 409
    finally:
        auth.client_ip = real
    assert not client.get("/health").json()["needs_setup"]


def test_first_account_from_the_environment(client, monkeypatch):
    monkeypatch.setenv("COORDINATOR_PASSWORD", "a-hosted-password")
    staff.create_from_environment()
    r = sign_in(client, "coordinator", "a-hosted-password")
    assert r.json()["workspace"] == "live" and r.json()["staff"]["admin"]
    assert sign_in(client, "coordinator", "syntropy2024").json()["workspace"] == "demo"


def test_staff_accounts(client, live):
    r = client.post("/staff", headers=live, json={"name": "Bala", "username": "Bala"}).json()
    sid, bala = r["staff"]["id"], headers(sign_in(client, "bala", r["password"]))
    assert "password_hash" not in client.get("/staff", headers=live).text
    assert client.get("/reports", headers=bala).status_code == 200
    for method, path in (("get", "/staff"), ("put", "/organisation"), ("post", "/exports/backup.zip/link")):
        kw = {"json": {"name": "X"}} if method == "put" else {}
        assert getattr(client, method)(path, headers=bala, **kw).status_code == 403, path
    assert client.post("/staff", headers=live, json={"name": "B", "username": "bala"}).status_code == 409

    me = next(s for s in client.get("/staff", headers=live).json() if s["username"] == "anita")
    assert client.delete(f"/staff/{me['id']}", headers=live).status_code == 409
    assert client.put(f"/staff/{me['id']}", headers=live, json={"admin": False}).status_code == 409  # the only admin
    client.put(f"/staff/{sid}", headers=live, json={"admin": True})
    assert client.get("/staff", headers=bala).status_code == 200
    client.post(f"/staff/{sid}/password", headers=live)
    assert client.get("/reports", headers=bala).status_code == 401  # signed out by the new password
    client.delete(f"/staff/{sid}", headers=live)
    assert len(client.get("/staff", headers=live).json()) == 1


def test_volunteers_and_staff_cannot_share_a_username(client, live):
    assert add(client, live, name="Anita Rao")["volunteer"]["username"] == "anita.rao"
    assert client.post("/staff", headers=live, json={"name": "A", "username": "anita.rao"}).status_code == 409


def test_changing_your_own_password(client, live, login):
    change = lambda h, current, new: client.post("/auth/password", headers=h, json={"current": current, "new": new})
    assert change(live, "wrong", "another-long-one").status_code == 400
    new = headers(change(live, "correct-horse", "another-long-one"))
    assert client.get("/reports", headers=live).status_code == 401
    assert client.get("/reports", headers=new).status_code == 200

    v = add(client, new)
    phone = headers(sign_in(client, "asha", v["password"]))
    phone = headers(change(phone, v["password"], "my-own-secret"))
    assert client.get(f"/volunteers/{v['volunteer']['id']}", headers=phone).status_code == 200
    assert sign_in(client, "asha", v["password"]).status_code == 401
    assert change(login("rahul"), "field2024", "hijacked-demo").status_code == 403


def test_demo_can_be_opened_without_a_password_or_turned_off(client, monkeypatch):
    demo = headers(client.post("/auth/demo", json={"role": "coordinator"}))
    assert client.post("/auth/demo", json={"role": "volunteer"}).json()["volunteer"]["username"] == "rahul"
    assert client.get("/staff", headers=demo).status_code == 403
    monkeypatch.setenv("DEMO_MODE", "off")
    assert client.post("/auth/demo", json={}).status_code == 404
    assert client.get("/reports", headers=demo).status_code == 401
    assert sign_in(client, "coordinator", "syntropy2024").status_code == 401


# -- Incidents --------------------------------------------------------------------------
def test_editing_an_incident(client, live):
    rid = report(client, live)["id"]
    r = client.put(f"/reports/{rid}", headers=live, json={"un_cluster": "Shelter", "priority_score": 9}).json()
    assert (r["un_cluster"], r["priority_score"], r["priority_reasoning"]) == ("Shelter", 9, "Priority set by Anita Admin.")
    assert client.put(f"/reports/{rid}", headers=live, json={"un_cluster": "Nonsense"}).status_code == 422
    assert client.put(f"/reports/{rid}", headers=live, json={"raw_transcription": " "}).status_code == 400
    log = client.get("/activity", headers=live).json()
    assert (log[0]["who"], log[0]["action"]) == ("Anita Admin", "Edited an incident")


def test_deploy_checks_the_team(client, live):
    a, b = (add(client, live, name=n)["volunteer"]["id"] for n in ("Asha", "Bina"))
    rid = report(client, live)["id"]
    send = lambda *ids: client.post(f"/reports/{rid}/deploy", headers=live, json={"volunteer_ids": list(ids)})
    count = lambda v: client.get(f"/volunteers/{v}", headers=live).json()["active_missions"]
    client.post(f"/volunteers/{b}/availability", headers=live, json={"available": False})
    assert send().status_code == 400
    assert send(a, b).status_code == send(a, "gone").status_code == 409
    assert count(a) == 0  # nobody is half assigned
    assert send(a, a).status_code == 200 and count(a) == 1
    assert send(a).status_code == 409
    client.post(f"/reports/{rid}/status", headers=live, json={"status": "pending_review"})
    assert count(a) == 0 and client.get(f"/reports/{rid}", headers=live).json()["deployed_team"] == []
    assert client.get(f"/volunteers/{a}/missions", headers=live).json() == []


def test_late_update_after_reopening_does_not_resolve_it(client, live):
    v = add(client, live)["volunteer"]["id"]
    rid = report(client, live)["id"]
    client.post(f"/reports/{rid}/deploy", headers=live, json={"volunteer_ids": [v]})
    client.post(f"/reports/{rid}/status", headers=live, json={"status": "pending_review"})
    r = client.post(f"/reports/{rid}/updates", headers=live, json={"volunteer_id": v, "status": "completed"})
    assert r.status_code == 200 and r.json()["status"] == "pending_review"


def test_deleting_an_incident_removes_its_file_and_frees_the_team(client, live):
    v = add(client, live)["volunteer"]["id"]
    rid = report(client, live)["id"]
    client.post(f"/reports/{rid}/deploy", headers=live, json={"volunteer_ids": [v]})
    assert client.delete(f"/reports/{rid}", headers=live).status_code == 200
    assert client.get("/files/search", headers=live).json() == []
    assert client.get(f"/volunteers/{v}", headers=live).json()["active_missions"] == 0


def test_places_in_the_working_area_come_first(client, live, monkeypatch):
    from app.services import geocode

    here = {"lat": "12.91", "lon": "77.64", "addresstype": "suburb", "importance": 0.2}
    far = {"lat": "28.6", "lon": "77.0", "addresstype": "suburb", "importance": 0.2}
    city = {"lat": "12.31", "lon": "76.65", "addresstype": "city", "importance": 0.6}
    monkeypatch.setattr(geocode, "_search", lambda q, towns_only=False, near=None:
                        [here, far] if near else [city] if q == "Mysuru" else [far, here])
    assert report(client, live, location="Sector 1")["latitude"] == 12.91
    assert report(client, live, location="Mysuru")["latitude"] == 12.31  # not the shop of that name here
    client.put("/organisation", headers=live, json={"name": "Test NGO", "radius_km": 0})
    assert report(client, live, location="Sector 1")["latitude"] is None  # could be either


def test_incidents_outside_the_working_area_are_marked(client, live):
    report(client, live, latitude=12.95, longitude=77.6)
    report(client, live, latitude=30.0, longitude=78.0)
    assert sorted(r["outside_area"] for r in client.get("/reports", headers=live).json()) == [False, True]


# -- Analysis that had to wait --------------------------------------------------------------
def fake_gemini(contents, json_mode=False):
    ai_services._last_error = None
    text = contents if isinstance(contents, str) else contents[0]
    if "classification engine" in text:
        return "Food Security"
    if "scoring assistant" in text:
        return json.dumps({"severity": 8, "urgency": 8, "vulnerability": 8, "certainty": 7, "gap_analysis": "Rations"})
    return json.dumps({"location": "Hebbal, Bengaluru", "category": "Food", "raw_transcription": "No rations left"})


def test_reports_are_analysed_once_gemini_is_back(client, live, monkeypatch):
    waiting, edited = report(client, live), report(client, live)
    assert waiting["analysis_pending"] and waiting["ai_mode"] == "offline-heuristic"
    client.put(f"/reports/{edited['id']}", headers=live, json={"priority_score": 1})
    assert client.post(f"/reports/{waiting['id']}/analyse", headers=live).status_code == 503

    monkeypatch.setattr(reanalysis, "GEMINI_API_KEY", "x")
    monkeypatch.setattr(ai_services, "_call_gemini", fake_gemini)
    reanalysis.catch_up()
    get = lambda r: client.get(f"/reports/{r['id']}", headers=live).json()
    r = get(waiting)
    assert (r["ai_mode"], r["un_cluster"], r["latitude"], r["analysis_pending"]) == ("gemini", "Food Security", 13.0354, False)
    assert (get(edited)["un_cluster"], get(edited)["priority_score"]) == ("Food Security", 1)
    assert client.get("/system", headers=live).json()["waiting_analysis"] == 0


def test_quota_errors_do_not_use_up_attempts(client, live, monkeypatch):
    r = report(client, live)

    def broke(*a, **k):
        ai_services._last_error = broke.error
        raise ai_services.AIUnavailableError(broke.error)

    monkeypatch.setattr(ai_services, "_last_error", None)
    monkeypatch.setattr(reanalysis, "GEMINI_API_KEY", "x")
    monkeypatch.setattr(ai_services, "_call_gemini", broke)
    pending = lambda: client.get(f"/reports/{r['id']}", headers=live).json()["analysis_pending"]
    broke.error = "429 RESOURCE_EXHAUSTED"
    for _ in range(5):
        reanalysis.catch_up()
    assert pending()
    broke.error = "400 this document cannot be processed"
    for _ in range(3):
        reanalysis.catch_up()
    assert not pending()


# -- Backups and exports ------------------------------------------------------------------------
def test_backup_and_restore(client, live, tmp_path):
    rid = report(client, live)["id"]
    url = client.post("/exports/backup.zip/link", headers=live).json()["url"]
    z = client.get(url)
    assert {n.split("/")[0] for n in zipfile.ZipFile(io.BytesIO(z.content)).namelist()} == {"live.db", "files"}
    assert client.get(url.replace("backup.zip", "volunteers.csv")).status_code == 403
    saved = tmp_path / "b.zip"
    saved.write_bytes(z.content)

    backup.daily()
    backup.daily()
    assert len(list((firebase_service.data_dir() / "backups").iterdir())) == 1

    client.delete(f"/reports/{rid}", headers=live)
    firebase_service.close_stores()
    bad = tmp_path / "bad.zip"
    bad.write_bytes(b"junk" * 100)
    with pytest.raises(SystemExit):
        backup.restore(bad)
    backup.restore(saved)
    assert client.get(f"/reports/{rid}", headers=live).status_code == 200
    f = client.get("/files/search", headers=live).json()[0]
    assert client.get(f["url"]).content.startswith(b"Clinic flooded")


def test_csv_export_cannot_carry_formulas(client, live):
    add(client, live, name="=HYPERLINK(1)", phone="+91 98450 11111")
    text = client.get(client.post("/exports/volunteers.csv/link", headers=live).json()["url"]).text
    assert "'=HYPERLINK(1)" in text and ",+91 98450 11111," in text


# -- Protection -----------------------------------------------------------------------------------
def test_uploaded_web_pages_are_never_shown_as_pages(client, live):
    client.post("/files/upload", headers=live, files={"file": ("x.html", b"<script>1</script>", "text/html")})
    r = client.get(client.get("/files/search", headers=live).json()[0]["url"])
    assert r.headers["content-type"] == "application/octet-stream"
    assert r.headers["content-disposition"].startswith("attachment") and r.headers["x-content-type-options"] == "nosniff"


def test_damaged_photos_are_refused(client, live):
    r = client.post("/process", headers=live, files={"file": ("x.jpg", b"<html>")})
    assert r.status_code == 400 and client.get("/files/search", headers=live).json() == []


def test_other_websites_and_huge_uploads_are_refused(client):
    r = client.get("/health", headers={"origin": "https://evil.example"})
    assert "access-control-allow-origin" not in r.headers
    assert client.get("/health", headers={"origin": "http://localhost:5000"}).headers["access-control-allow-origin"]
    assert client.post("/process", headers={"content-length": str(30 * 1024 * 1024)}).status_code == 413


def test_errors_do_not_leak_details(client, live, monkeypatch):
    from app.routes import reports

    def boom(*a):
        raise RuntimeError("secret path C:/x")

    monkeypatch.setattr(reports.organisation, "get", boom)
    r = client.get("/reports", headers=live)
    assert r.status_code == 500 and "secret" not in r.text and r.headers["x-request-id"] in r.json()["detail"]


def test_two_uploads_at_once_stay_in_their_own_data(client, live, login):
    from concurrent.futures import ThreadPoolExecutor

    demo = login("rahul")
    with ThreadPoolExecutor(8) as pool:
        list(pool.map(lambda i: report(client, live if i % 2 else demo, text=f"note {i}"), range(16)))
    texts = {r["raw_transcription"] for r in client.get("/reports", headers=live).json()}
    assert texts == {f"note {i}" for i in range(1, 16, 2)}
