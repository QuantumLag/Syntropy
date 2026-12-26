import asyncio
import logging
import os
from contextlib import asynccontextmanager

from fastapi import Depends, FastAPI, Form, HTTPException, Request, UploadFile
from fastapi.concurrency import run_in_threadpool
from fastapi.middleware.cors import CORSMiddleware
from fastapi.middleware.gzip import GZipMiddleware
from fastapi.responses import RedirectResponse
from fastapi.staticfiles import StaticFiles

from app.config import MODEL_NAME
from app.middleware import RequestMiddleware
from app.routes import admin, auth, connect, files, reports, sync, volunteers
from app.services import backup, geocode, reanalysis, staff
from app.services.ai_services import ai_status
from app.services.auth import Principal, client_ip, current_user, require_coordinator, throttle
from app.services.firebase_service import (
    backend_name, close_stores, demo_enabled, get_db, initialize_firebase, pinned_workspace,
)
from app.services.ingest import ingest_report

logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(name)s: %(message)s")
logger = logging.getLogger("syntropy")

UPKEEP_SECONDS = 300


def _upkeep() -> None:
    """Things that must happen even when nobody has the app open."""
    for job in (backup.daily, geocode.resolve_pending, reanalysis.catch_up):
        try:
            with pinned_workspace("live"):
                job()
        except Exception:
            logger.exception("Upkeep failed: %s", job.__name__)


async def _upkeep_loop() -> None:
    await asyncio.sleep(10)
    while True:
        await run_in_threadpool(_upkeep)
        await asyncio.sleep(UPKEEP_SECONDS)


@asynccontextmanager
async def lifespan(app: FastAPI):
    initialize_firebase()
    try:
        staff.create_from_environment()
    except HTTPException as e:
        logger.error("COORDINATOR_PASSWORD wasn't used: %s", e.detail)
    if staff.needs_setup():
        logger.warning("No accounts yet. Open the app and choose Set up. Setup code for other devices: %s",
                       staff.setup_code())
    upkeep = asyncio.create_task(_upkeep_loop())
    yield
    upkeep.cancel()
    close_stores()


app = FastAPI(title="Syntropy API", lifespan=lifespan)

# The last one added sees a request first. The web app comes from this same address; other
# websites can't call the API unless they're listed in CORS_ORIGINS.
app.add_middleware(RequestMiddleware)
app.add_middleware(GZipMiddleware, minimum_size=1024)
app.add_middleware(
    CORSMiddleware,
    allow_origins=[o.strip() for o in os.getenv("CORS_ORIGINS", "").split(",") if o.strip()],
    allow_origin_regex=r"http://(localhost|127\.0\.0\.1)(:\d+)?",  # `flutter run` during development
    allow_methods=["*"],
    allow_headers=["*"],
)

for module in (auth, connect, sync, reports, volunteers, files, admin):
    app.include_router(module.router)


@app.get("/health")
def health(request: Request):
    """Public, so it only says what the sign-in screen and uptime checks need."""
    with pinned_workspace("live"):
        get_db().collection("settings").document("organisation").get()  # proves the database answers
    setup = staff.needs_setup()
    return {
        "status": "ok",
        "demo": demo_enabled(),
        "needs_setup": setup,
        "setup_code_required": setup and auth.code_required(request),
    }


@app.get("/system")
def system(user: Principal = Depends(require_coordinator)):
    return {
        "workspace": user.workspace,
        "demo": demo_enabled(),
        "datastore": backend_name(),
        "model": MODEL_NAME,
        "backups": backup.supported(),
        "waiting_analysis": sum(1 for _ in get_db().collection("reports").where("analysis_pending", "==", True).stream()),
        **ai_status(),
    }


@app.post("/process")
async def process(
    request: Request,
    file: UploadFile,
    location: str = Form("", max_length=200),
    reported_by: str = Form("", max_length=120),
    notes: str = Form("", max_length=5000),
    volunteer_id: str = Form(""),
    client_id: str = Form(""),
    captured_at: str = Form(""),
    latitude: float | None = Form(None, ge=-90, le=90),
    longitude: float | None = Form(None, ge=-180, le=180),
    user: Principal = Depends(current_user),
):
    """
    Ingestion Layer: stores the raw file in the vault, extracts its content,
    runs the AI pipeline and stores the resulting report. Safe to retry with the
    same client_id.
    """
    if user.workspace == "demo":  # open to anyone, so it can't be allowed to use up the AI quota
        throttle(f"demo-report:{client_ip(request)}", 30, 3600)
    return await run_in_threadpool(
        ingest_report,
        await file.read(),
        file.filename or "",
        file.content_type,
        location=location,
        reported_by=reported_by or user.name,
        notes=notes,
        volunteer_id=(volunteer_id.strip() or None) if user.is_coordinator else user.sub,
        client_id=client_id.strip() or None,
        captured_at=captured_at,
        latitude=latitude,
        longitude=longitude,
    )


class _WebApp(StaticFiles):
    """Serves the built Flutter app; browsers must revalidate so updates show up."""

    async def get_response(self, path, scope):
        response = await super().get_response(path, scope)
        response.headers["Cache-Control"] = "no-cache"
        return response


# Mounted last so API routes win. One address then serves both the app and its API.
if (connect.WEB_BUILD / "index.html").exists():
    app.mount("/", _WebApp(directory=connect.WEB_BUILD, html=True), name="web")
else:

    @app.get("/", include_in_schema=False)
    def root():
        return RedirectResponse("/docs")
