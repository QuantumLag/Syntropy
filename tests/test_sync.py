import base64
import json
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, timedelta, timezone

HEBBAL = "rep-hebbal-borehole"  # deployed; Rahul (vol-04) leads


def iso(hours_ago):
    return (datetime.now(timezone.utc) - timedelta(hours=hours_ago)).isoformat()


def send_report(client, headers, **data):
    return client.post(
        "/process",
        headers=headers,
        files={"file": ("note.txt", b"40 families without drinking water at the camp", "text/plain")},
        data={"location": "Camp 7", "client_id": "report-0001", **data},
    )


def test_everything_needs_a_token(client):
    for method, path in [
        ("get", "/reports"), ("get", f"/reports/{HEBBAL}"), ("get", "/volunteers"),
        ("get", "/volunteers/vol-04"), ("get", "/files/search"), ("post", "/admin/reset-demo"),
        ("post", "/sync/bundle"), ("post", f"/reports/{HEBBAL}/deploy"),
    ]:
        assert getattr(client, method)(path).status_code == 401, path
    assert client.get("/reports", headers={"Authorization": "Bearer abc.def"}).status_code == 401


def test_volunteers_cannot_act_as_coordinator_or_each_other(client, login):
    rahul = login("rahul")
    assert client.get("/reports", headers=rahul).status_code == 403
    assert client.post("/admin/reset-demo", headers=rahul).status_code == 403
    assert client.get("/volunteers/vol-04/missions", headers=rahul).status_code == 200
    assert client.get("/volunteers/vol-01/missions", headers=rahul).status_code == 403
    r = client.post(f"/reports/{HEBBAL}/updates", headers=rahul, json={"volunteer_id": "vol-01", "status": "note"})
    assert r.status_code == 403


def test_repeated_wrong_passwords_are_throttled(client):
    codes = [client.post("/auth/login", json={"username": "rahul", "password": "x"}).status_code for _ in range(9)]
    assert codes == [401] * 8 + [429]


def test_retried_report_is_stored_once_with_field_time_and_gps(client, login, coordinator):
    before = len(client.get("/reports", headers=coordinator).json())
    files_before = len(client.get("/files/search", headers=coordinator).json())
    at = iso(50)
    rahul = login("rahul")
    with ThreadPoolExecutor(3) as pool:  # a retry overlapping the original
        rs = list(pool.map(lambda _: send_report(client, rahul, captured_at=at, latitude=12.5, longitude=77.25), range(3)))
    assert [r.status_code for r in rs] == [200] * 3, rs[0].text
    assert sum(bool(r.json().get("duplicate")) for r in rs) == 2
    reports = client.get("/reports", headers=coordinator).json()
    assert len(reports) == before + 1
    assert len(client.get("/files/search", headers=coordinator).json()) == files_before + 1
    r = next(r for r in reports if r["id"] == "rep-report-0001")
    assert r["created_at"] == at and r["received_at"] > at
    assert (r["latitude"], r["longitude"]) == (12.5, 77.25)
    assert r["reported_by_volunteer_id"] == "vol-04"


def test_bad_client_id_and_future_clock(client, login):
    h = login("rahul")
    assert send_report(client, h, client_id="../../etc/passwd").status_code == 400
    r = send_report(client, h, captured_at=iso(-48))
    assert r.json()["created_at"] <= datetime.now(timezone.utc).isoformat()


def test_retried_completion_counts_once(client, login):
    h = login("rahul")
    before = client.get("/volunteers/vol-04", headers=h).json()
    body = {"volunteer_id": "vol-04", "status": "completed", "client_id": "update-0001", "at": iso(0)}
    a = client.post(f"/reports/{HEBBAL}/updates", headers=h, json=body)
    b = client.post(f"/reports/{HEBBAL}/updates", headers=h, json=body)
    assert a.status_code == b.status_code == 200 and b.json()["duplicate"]
    after = client.get("/volunteers/vol-04", headers=h).json()
    assert after["missions_completed"] == before["missions_completed"] + 1
    assert after["active_missions"] == before["active_missions"] - 1


def test_completion_arriving_after_coordinator_resolved(client, login, coordinator):
    h = login("rahul")
    client.post(f"/reports/{HEBBAL}/status", headers=coordinator, json={"status": "resolved"})
    mid = client.get("/volunteers/vol-04", headers=h).json()["active_missions"]
    r = client.post(f"/reports/{HEBBAL}/updates", headers=h, json={"volunteer_id": "vol-04", "status": "completed", "at": iso(5)})
    assert r.status_code == 200
    assert client.get("/volunteers/vol-04", headers=h).json()["active_missions"] == mid


def test_note_does_not_change_mission_step(client, login):
    h = login("rahul")
    step = lambda: next(m for m in client.get("/volunteers/vol-04/missions", headers=h).json() if m["id"] == HEBBAL)["my_status"]
    before = step()
    client.post(f"/reports/{HEBBAL}/updates", headers=h, json={"volunteer_id": "vol-04", "status": "note", "note": "road blocked"})
    assert step() == before != "note"


def test_bundle_import_then_phone_syncs_the_same_items(client, login, coordinator):
    bundle = {
        "format": "syntropy-bundle", "version": 1, "volunteer_id": "vol-04",
        "items": [
            {"client_id": "report-0001", "kind": "report", "created_at": iso(30),
             "payload": {"location": "Camp 7"},
             "file": {"name": "note.txt", "data": base64.b64encode(b"no water, 40 families").decode()}},
            {"client_id": "update-0001", "kind": "update", "created_at": iso(29),
             "payload": {"report_id": HEBBAL, "status": "note", "note": "bridge is out"}},
            {"client_id": "update-0002", "kind": "update", "created_at": iso(28),
             "payload": {"report_id": "gone", "status": "note"}},
        ],
    }
    send = lambda h: client.post("/sync/bundle", headers=h, files={"file": ("b.syntropy", json.dumps(bundle))})
    r = send(coordinator).json()
    assert (r["imported"], r["duplicates"], len(r["errors"])) == (2, 0, 1), r
    assert send(coordinator).json()["duplicates"] == 2
    assert send(login("rahul")).status_code == 403
    assert send_report(client, login("rahul")).json()["duplicate"]
    assert client.post("/sync/bundle", headers=coordinator, files={"file": ("x", b"[]")}).status_code == 400


def test_vault_links_are_signed(client, coordinator):
    f = client.get("/files/search", headers=coordinator).json()[0]
    assert client.get(f["url"]).status_code == 200
    assert client.get(f["url"].split("?")[0]).status_code == 403
    assert client.get(f["url"][:-1] + ("0" if f["url"][-1] != "0" else "1")).status_code == 403
