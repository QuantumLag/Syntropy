from tools import web_app


def test_packed_web_app_matches_the_code():
    assert web_app.packed_hash() == web_app.source_hash(), \
        "The app changed. Run .\\start.ps1 -Build and commit tools/web_app.zip."


def test_unpack_replaces_an_old_build_once(tmp_path, monkeypatch):
    built = tmp_path / "build" / "web"
    built.mkdir(parents=True)
    (built / "index.html").write_text("old")
    monkeypatch.setattr(web_app, "BUILT", built)
    monkeypatch.setattr(web_app, "STAMP", tmp_path / "build" / ".web_app")
    web_app.unpack()
    assert "old" != (built / "index.html").read_text() and (built / "main.dart.js").exists()
    (built / "index.html").write_text("my own build")
    web_app.unpack()
    assert (built / "index.html").read_text() == "my own build"
