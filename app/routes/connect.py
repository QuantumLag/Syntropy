"""How phones find and install the app: /get (scan the QR code) and the APK download."""

import os
import socket
from pathlib import Path

from fastapi import APIRouter, HTTPException, Request
from fastapi.responses import FileResponse, HTMLResponse

router = APIRouter(tags=["connect"])

_DASHBOARD = Path(__file__).resolve().parents[2] / "ngo_dashboard"
WEB_BUILD = _DASHBOARD / "build" / "web"
APK = Path(os.getenv("APK_PATH") or _DASHBOARD / "build" / "app" / "outputs" / "flutter-apk" / "app-release.apk")


def _lan_ip() -> str | None:
    """The address other devices on this network use to reach us."""
    try:
        with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as s:
            s.connect(("192.0.2.1", 80))  # no packet is sent; this only selects a route
            return s.getsockname()[0]
    except OSError:
        return None


@router.get("/connect-info")
def connect_info(request: Request):
    public = (os.getenv("PUBLIC_URL") or "").rstrip("/") or None
    ip = _lan_ip()
    port = request.url.port or (443 if request.url.scheme == "https" else 80)
    return {
        "url": public or (f"http://{ip}:{port}" if ip else None),
        "public": public is not None,
        "apk_available": APK.exists(),
    }


@router.get("/download/syntropy.apk", include_in_schema=False)
def download_apk():
    if not APK.exists():
        raise HTTPException(status_code=404, detail="The Android app hasn't been built. Run .\\start.ps1 -BuildApk")
    return FileResponse(APK, filename="syntropy.apk", media_type="application/vnd.android.package-archive")


@router.get("/get", response_class=HTMLResponse, include_in_schema=False)
def get_app():
    android = (
        '<a class="btn" href="/download/syntropy.apk">Download for Android</a>'
        f"<p class=note>{APK.stat().st_size / 1e6:.0f} MB. Open the file when it finishes. Android will ask "
        "you to allow installs from your browser the first time.</p>"
        if APK.exists()
        else "<p class=note>The Android app isn't available on this server yet. Use the web version below.</p>"
    )
    return f"""<!doctype html><html lang=en><meta charset=utf-8>
<meta name=viewport content="width=device-width,initial-scale=1"><title>Get Syntropy</title>
<style>
body{{font:16px/1.5 system-ui,sans-serif;margin:0;background:#f6f7f9;color:#18212b}}
main{{max-width:420px;margin:0 auto;padding:32px 20px}}
img{{width:64px;height:64px;border-radius:14px}} h1{{font-size:24px;margin:16px 0 4px}}
.btn{{display:block;text-align:center;padding:14px;border-radius:10px;background:#0b5c55;color:#fff;
text-decoration:none;font-weight:600;margin-top:24px}}
.alt{{background:#fff;color:#0b5c55;border:1px solid #cfd6dc}} .note{{color:#5b6673;font-size:14px}}
</style><main><img src="/icons/Icon-192.png" alt=""><h1>Syntropy</h1>
<p>Missions and field reports for volunteers. Works without signal and sends your reports when you're back online.</p>
{android}
<a class="btn alt" href="/">Open in the browser</a>
<p class=note>iPhone: open in Safari, then Share &rarr; Add to Home Screen.</p></main></html>"""
