import logging
import os
from contextlib import asynccontextmanager

from fastapi import Depends, FastAPI, Form, HTTPException, UploadFile
from fastapi.middleware.cors import CORSMiddleware
from fastapi.concurrency import run_in_threadpool
from fastapi.responses import RedirectResponse
from fastapi.staticfiles import StaticFiles

from app.config import MODEL_NAME
from app.services.ai_services import ai_status
from app.routes import auth, connect, files, reports, sync, volunteers
from app.services.auth import Principal, current_user, using_demo_passwords
from app.services.firebase_service import backend_name, initialize_firebase
from app.services.ingest import ingest_report

logging.basicConfig(level=logging.INFO, format="%(levelname)s %(name)s: %(message)s")


@asynccontextmanager
async def lifespan(app: FastAPI):
    """Initialize the datastore once when the server starts."""
    initialize_firebase()
    yield


app = FastAPI(title="Syntropy API", lifespan=lifespan)

# The Flutter web dashboard runs on a different origin (e.g. localhost:5000).
_origins = [o.strip() for o in os.getenv("CORS_ORIGINS", "*").split(",") if o.strip()]
app.add_middleware(
    CORSMiddleware,
    allow_origins=_origins,
    allow_methods=["*"],
    allow_headers=["*"],
)

app.include_router(auth.router)
app.include_router(connect.router)
app.include_router(sync.router)
app.include_router(reports.router)
app.include_router(volunteers.router)
app.include_router(volunteers.admin_router)
app.include_router(files.router)



@app.get("/health")
def health():
    return {
        "status": "ok",
        "datastore": backend_name(),
        "model": MODEL_NAME,
        "demo_logins": using_demo_passwords(),
        **ai_status(),
    }


@app.post("/process")
async def process(
    file: UploadFile,
    location: str = Form(""),
    reported_by: str = Form(""),
    notes: str = Form(""),
    volunteer_id: str = Form(""),
    client_id: str = Form(""),
    captured_at: str = Form(""),
    latitude: float | None = Form(None),
    longitude: float | None = Form(None),
    user: Principal = Depends(current_user),
):
    """
    Ingestion Layer: stores the raw file in the vault, extracts its content,
    runs the AI pipeline and stores the resulting report. Safe to retry with the
    same client_id.
    """
    data = await file.read()
    try:
        return await run_in_threadpool(
            ingest_report,
            data,
            file.filename or "",
            file.content_type,
            location=location,
            reported_by=reported_by,
            notes=notes,
            volunteer_id=(volunteer_id.strip() or None) if user.is_coordinator else user.sub,
            client_id=client_id.strip() or None,
            captured_at=captured_at,
            latitude=latitude,
            longitude=longitude,
        )
    except HTTPException:
        raise
    except Exception as e:
        logging.getLogger(__name__).exception("Processing failed")
        raise HTTPException(status_code=500, detail=f"Processing failed: {e}")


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
