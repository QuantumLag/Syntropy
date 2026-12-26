import io
import time

import pytest

from app.services import firebase_service, geocode


def add(client, headers, **fields):
    r = client.post("/volunteers", json={"name": "Asha Rao", "specialty": "Health / Nursing", **fields}, headers=headers)
    assert r.status_code == 200, r.text
    return r.json()


def sign_in(client, username, password):
    return client.post("/auth/login", json={"username": username, "password": password})


def report(client, headers, text="Clinic flooded, patients need medicine", **data):
    r = client.post("/process", headers=headers, files={"file": ("n.txt", text.encode())}, data=data)
    assert r.status_code == 200, r.text
    return r.json()


def wait_for(check):
    for _ in range(60):
        if check():
            return True
        time.sleep(0.05)
    return False


def test_real_and_demo_data_are_used_side_by_side(client, live, coordinator):
    demo = len(client.get("/reports", headers=coordinator).json())
    assert demo > 0 and client.get("/reports", headers=live).json() == client.get("/volunteers", headers=live).json() == []
    report(client, live)
    assert len(client.get("/reports", headers=live).json()) == 1
    assert len(client.get("/reports", headers=coordinator).json()) == demo
    assert client.post("/admin/reset-demo", headers=live).status_code == 409
    assert client.post("/admin/reset-demo", headers=coordinator).status_code == 200
    firebase_service.close_stores()  # as after a restart
    assert len(client.get("/reports", headers=live).json()) == 1


def test_demo_accounts_never_reach_real_data(client, live, login):
    real = report(client, live)
    for who in (login("rahul"), login("coordinator", "syntropy2024")):
        assert client.get(f"/reports/{real['id']}", headers=who).status_code == 404
    sent = report(client, login("rahul"))
    assert client.get(f"/reports/{sent['id']}", headers=live).status_code == 404
    link = client.get("/files/search", headers=live).json()[0]["url"]
    assert client.get(link).status_code == 200
    assert client.get(link.replace("ws=live", "ws=demo")).status_code == 403


def test_each_volunteer_has_their_own_password(client, live):
    a, b = add(client, live), add(client, live)
    assert (a["volunteer"]["username"], b["volunteer"]["username"]) == ("asha", "asha.rao")
    assert "password_hash" not in str(a["volunteer"]) + client.get("/volunteers", headers=live).text
    assert sign_in(client, "asha", b["password"]).status_code == 401
    ok = sign_in(client, "asha", a["password"])
    assert ok.status_code == 200 and "password_hash" not in ok.text
    phone, vid = {"Authorization": f"Bearer {ok.json()['token']}"}, a["volunteer"]["id"]
    assert client.get(f"/volunteers/{vid}", headers=phone).status_code == 200
    assert client.post("/volunteers", json={"name": "X"}, headers=phone).status_code == 403

    new = client.post(f"/volunteers/{vid}/password", headers=live).json()["password"]
    assert client.get(f"/volunteers/{vid}", headers=phone).status_code == 401
    assert sign_in(client, "asha", a["password"]).status_code == 401
    token = sign_in(client, "asha", new).json()["token"]
    assert client.delete(f"/volunteers/{vid}", headers=live).status_code == 200
    assert client.get(f"/volunteers/{vid}", headers={"Authorization": f"Bearer {token}"}).status_code == 401


def test_edit_volunteer(client, live):
    v = add(client, live, location="Hebbal, Bengaluru")["volunteer"]
    assert v["latitude"] == 13.0354
    r = client.put(f"/volunteers/{v['id']}", headers=live,
                   json={"name": "Asha R", "specialty": "Health", "location": "Nowhere Known"}).json()
    assert r["name"] == "Asha R" and r["latitude"] is None and r["username"] == "asha"


def test_volunteer_on_a_mission_cannot_be_removed(client, live):
    v = add(client, live)["volunteer"]
    r = report(client, live)
    client.post(f"/reports/{r['id']}/deploy", json={"volunteer_ids": [v["id"]]}, headers=live)
    assert client.delete(f"/volunteers/{v['id']}", headers=live).status_code == 409


CSV = (
    "\ufeffFull Name;Mobile Number;Skills;Experience;City;Languages\r\n"
    "Dr. Meena Pillai;+91 98450 11111;Doctor;Senior;Hebbal, Bengaluru;English, Tamil\r\n"
    ";;;;;\r\n"
    ";9999999999;Nurse;;;\r\n"
    "José Álvarez;9845022222;Juggling;;;\r\n"
    "Meena again;098450 11111;Doctor;;;\r\n"
)


def test_import_csv(client, live):
    send = lambda: client.post("/volunteers/import", files={"file": ("v.csv", CSV.encode())}, headers=live).json()
    r = send()
    assert [(p["name"], p["username"]) for p in r["added"]] == [("Dr. Meena Pillai", "meena"), ("José Álvarez", "jose")]
    assert len(r["skipped"]) == 2 and "no name" in r["skipped"][0]
    assert "Juggling" in r["notes"][0]
    assert sign_in(client, "meena", r["added"][0]["password"]).status_code == 200
    meena = lambda: next(v for v in client.get("/volunteers", headers=live).json() if v["username"] == "meena")
    assert wait_for(lambda: meena()["latitude"] == 13.0354)
    assert meena()["experience_level"] == "Expert" and meena()["languages"] == ["English", "Tamil"]
    assert send()["added"] == []


def test_import_excel_and_bad_files(client, live):
    from openpyxl import Workbook

    wb = Workbook()
    wb.active.append(["Name", "Phone", "Skill"])
    wb.active.append(["Imran Ali", 9845033333, "Driver"])
    buf = io.BytesIO()
    wb.save(buf)
    up = lambda name, data: client.post("/volunteers/import", files={"file": (name, data)}, headers=live)
    assert up("v.xlsx", buf.getvalue()).json()["added"][0]["phone"] == "9845033333"
    assert up("v.xlsx", b"nonsense").status_code == 400
    assert up("v.csv", b"Phone,Skill\n1,2\n").status_code == 400
    assert up("v.pdf", b"x").status_code == 400
    assert client.get("/volunteers/import-template.csv").text.startswith("Name,")


def test_locations_are_looked_up_or_left_unknown(client, live):
    r = report(client, live, location="Rishikesh, Uttarakhand")
    assert (r["latitude"], r["location_source"]) == (30.0869, "place_name")
    for vague in ("Some Camp Nobody Knows", "Karnataka", "Sector 14", ""):
        r = report(client, live, location=vague)
        assert r["latitude"] is None and r["location_source"] is None, vague
    r = report(client, live, location="Rishikesh, Uttarakhand", latitude=30.1, longitude=78.3)
    assert (r["latitude"], r["location_source"]) == (30.1, "gps")


def test_town_named_like_its_district(client, live):
    assert report(client, live, location="Amreli, Gujarat")["latitude"] == 21.60
    assert report(client, live, location="Amreli district")["latitude"] is None


def test_photo_reports_link_to_their_photo(client, coordinator):
    reports = {r["id"]: r for r in client.get("/reports", headers=coordinator).json()}
    assert client.get(reports["rep-garbage"]["photo_url"]).headers["content-type"] == "image/jpeg"
    assert "photo_url" not in reports["rep-hebbal-borehole"]


def test_demo_stays_in_bangalore_with_every_photo_present():
    from app.services.demo_seed import _UPLOAD_FILES, build_seed
    from app.services.matcher_service import _haversine_km

    seed = build_seed()
    for d in [*seed["reports"].values(), *seed["volunteers"].values()]:
        assert _haversine_km(12.9716, 77.5946, d["latitude"], d["longitude"]) < 25, d["location"]
    for key, (*_, report_id) in _UPLOAD_FILES.items():
        assert f"file-{key}" in seed["raw_files"]
        assert report_id is None or report_id in seed["reports"]


def test_no_distance_without_a_known_location(client, live):
    add(client, live, location="Hebbal, Bengaluru")
    r = report(client, live)
    b = client.get(f"/reports/{r['id']}/briefing", headers=live).json()
    assert b["matched_volunteers"][0]["distance_km"] is None
    assert client.get(f"/reports/{r['id']}", headers=live).json()["latitude"] is None

    url = f"/reports/{r['id']}/location"
    assert client.put(url, json={"location": "Atlantis"}, headers=live).status_code == 404
    assert client.put(url, json={"latitude": 91, "longitude": 0}, headers=live).status_code == 422
    client.put(url, json={"latitude": 13.0, "longitude": 77.6}, headers=live)
    b = client.get(f"/reports/{r['id']}/briefing", headers=live).json()
    assert 3 < b["matched_volunteers"][0]["distance_km"] < 5
    assert client.put(url, json={"location": "Rishikesh, Uttarakhand"}, headers=live).json()["latitude"] == 30.0869


def test_someone_nearby_beats_a_specialist_far_away(client, live):
    add(client, live, name="Far Nurse", location="Hebbal, Bengaluru")
    add(client, live, name="Near Driver", specialty="Logistics", location="Rishikesh, Uttarakhand")
    r = report(client, live, location="Rishikesh, Uttarakhand")
    team = client.get(f"/reports/{r['id']}/briefing", headers=live).json()["matched_volunteers"]
    assert [v["name"] for v in team] == ["Near Driver", "Far Nurse"]


def test_no_volunteers_means_no_suggestions(client, live):
    r = report(client, live)
    assert client.get(f"/reports/{r['id']}/briefing", headers=live).json()["matched_volunteers"] == []


def test_lookup_is_retried_when_the_internet_was_down(client, live, monkeypatch):
    working = geocode._search

    def down(q, towns_only=False, near=None):
        raise geocode.GeocoderUnavailable("offline")

    monkeypatch.setattr(geocode, "_search", down)
    r = report(client, live, location="Rishikesh, Uttarakhand")
    assert r["latitude"] is None and r["location_lookup"] == "pending"
    monkeypatch.setattr(geocode, "_search", working)
    get = lambda: client.get("/reports", headers=live).json()[0]
    assert wait_for(lambda: get()["latitude"] == 30.0869)


def test_ai_coordinates_only_count_when_written_in_the_report():
    from app.routes.process import _written_in

    at = {"latitude": 12.9716, "longitude": 77.5946}
    assert _written_in({**at, "raw_transcription": "GPS 12.97163, 77.59461 camp"})
    assert not _written_in({**at, "raw_transcription": "Camp near Bangalore, 12 families"})


def test_old_data_file_is_moved_into_the_database(tmp_path):
    from app.services.local_store import DamagedDatabase, LocalStore

    old = tmp_path / "live_db.json"
    old.write_text('{"reports": {"a": {"x": "ü"}}}', encoding="utf-8")
    store = LocalStore(tmp_path / "live.db", old)
    assert store.collection("reports").document("a").get().to_dict() == {"x": "ü"}
    assert not old.exists() and (tmp_path / "live_db.imported.json").exists()
    store.close()
    (tmp_path / "live.db").write_bytes(b"not a database at all" * 50)
    with pytest.raises(DamagedDatabase):  # never quietly starts empty
        LocalStore(tmp_path / "live.db")


def test_a_failed_batch_changes_nothing(tmp_path):
    from app.services.local_store import LocalStore

    store = LocalStore(tmp_path / "x.db")
    store.collection("c").document("a").set({"n": 1})
    with pytest.raises(KeyError):
        with store.batch():
            store.collection("c").document("a").update({"n": 2})
            store.collection("c").document("missing").update({"n": 2})
    assert store.collection("c").document("a").get().to_dict() == {"n": 1}
    store.close()
