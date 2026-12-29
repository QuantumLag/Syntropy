"""The ready-built web app, so running Syntropy needs only Python and not Flutter.

    python tools/web_app.py unpack   # put web_app.zip in place, if it changed (the start scripts do this)
    python tools/web_app.py pack     # after `flutter build web`: refresh web_app.zip, then commit it
"""
import hashlib
import sys
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
APP = ROOT / "ngo_dashboard"
BUILT = APP / "build" / "web"
ZIP = Path(__file__).with_name("web_app.zip")
# Outside build/web, so a build of your own isn't replaced by the packed one.
STAMP = APP / "build" / ".web_app"


def source_hash() -> str:
    """Identifies the code the web app was built from, whatever the line endings."""
    digest = hashlib.sha256()
    files = [APP / "pubspec.yaml", APP / "pubspec.lock"]
    for folder in ("lib", "web", "assets"):
        files += [p for p in (APP / folder).rglob("*") if p.is_file()]
    for path in sorted(files, key=lambda p: p.relative_to(APP).as_posix()):
        digest.update(path.relative_to(APP).as_posix().encode() + b"\0")
        digest.update(path.read_bytes().replace(b"\r\n", b"\n") + b"\0")
    return digest.hexdigest()


def packed_hash() -> str:
    with zipfile.ZipFile(ZIP) as z:
        return z.comment.decode()


def _needed(name: str) -> bool:
    # Debug symbols and renderers this build doesn't use: more than half of the size.
    return not (name.endswith(".symbols") or name.startswith(("canvaskit/skwasm", "canvaskit/wimp")))


def _mark() -> None:
    STAMP.parent.mkdir(parents=True, exist_ok=True)
    STAMP.write_text(hashlib.sha256(ZIP.read_bytes()).hexdigest())


def pack() -> None:
    with zipfile.ZipFile(ZIP, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as z:
        for path in sorted(p for p in BUILT.rglob("*") if p.is_file()):
            name = path.relative_to(BUILT).as_posix()
            if _needed(name):
                z.writestr(zipfile.ZipInfo(name), path.read_bytes(), zipfile.ZIP_DEFLATED)
        z.comment = source_hash().encode()
    _mark()
    print(f"Packed {ZIP.name}: {ZIP.stat().st_size / 1e6:.1f} MB")


def unpack() -> None:
    current = hashlib.sha256(ZIP.read_bytes()).hexdigest()
    if (BUILT / "index.html").exists() and STAMP.exists() and STAMP.read_text() == current:
        return
    with zipfile.ZipFile(ZIP) as z:
        for name in z.namelist():
            target = BUILT / name
            target.parent.mkdir(parents=True, exist_ok=True)
            if target.exists():
                target.chmod(0o644)  # OneDrive marks synced files read-only
            target.write_bytes(z.read(name))
    _mark()
    print("Web app updated.")


if __name__ == "__main__":
    {"pack": pack, "unpack": unpack}[sys.argv[1]]()
