import os
from contextlib import asynccontextmanager

from fastapi import FastAPI, HTTPException, UploadFile

from app.routes.process import process_file
from app.services.firebase_service import initialize_firebase
from app.routes import reports # Import the new reports router
from app.routes import files # Import the new files router


@asynccontextmanager
async def lifespan(app: FastAPI):
    """Run Firebase initialization once when the server starts."""
    initialize_firebase() 
    yield

app = FastAPI(lifespan=lifespan)

# Register the new Strategic Briefing layer routes
app.include_router(reports.router)

# Register the files router for Centralized Intake
app.include_router(files.router)

EXTENSION_TO_TYPE = {
    # Images
    ".jpg": "image", ".jpeg": "image", ".png": "image",
    ".gif": "image", ".bmp": "image", ".webp": "image",
    # Audio
    ".wav": "audio", ".mp3": "audio", ".ogg": "audio", ".flac": "audio",
    # PDF
    ".pdf": "pdf",
    # Text
    ".txt": "text", ".csv": "text", ".md": "text",
}

@app.post("/process")
async def process(file: UploadFile):
    """
    Ingestion Layer:
    Handles file upload, content extraction, AI processing, and storage.
    """
    _, ext = os.path.splitext(file.filename or "")
    file_type = EXTENSION_TO_TYPE.get(ext.lower())
    
    if file_type is None:
        raise HTTPException(
            status_code=400,
            detail=f"Unsupported file type: '{ext}'. Supported: images, audio, pdf, text."
        )

    os.makedirs("uploads", exist_ok=True)
    file_path = f"uploads/{file.filename}"
    with open(file_path, "wb") as f:
        f.write(await file.read())

    result = process_file(file_path, file_type)
    return result