import logging
import mimetypes
from dataclasses import dataclass, field

import pdfplumber

logger = logging.getLogger(__name__)

# Gemini accepts these natively as inline data.
_MIME_OVERRIDES = {
    ".mp3": "audio/mp3",
    ".wav": "audio/wav",
    ".ogg": "audio/ogg",
    ".flac": "audio/flac",
    ".m4a": "audio/mp4",
    ".aac": "audio/aac",
    ".jpg": "image/jpeg",
    ".jpeg": "image/jpeg",
    ".png": "image/png",
    ".webp": "image/webp",
    ".gif": "image/gif",
    ".bmp": "image/bmp",
    ".pdf": "application/pdf",
}


@dataclass
class ExtractedContent:
    """Normalized input for the AI pipeline.

    `text` holds any text we could extract locally. `media` holds raw bytes for
    inputs that must be interpreted by the multimodal model (images, audio,
    scanned PDFs).
    """

    file_type: str
    text: str = ""
    media: bytes | None = None
    mime_type: str | None = None
    notes: list[str] = field(default_factory=list)

    @property
    def has_media(self) -> bool:
        return self.media is not None


def _mime_for(path: str) -> str:
    ext = ("." + path.rsplit(".", 1)[-1]).lower() if "." in path else ""
    return _MIME_OVERRIDES.get(ext) or mimetypes.guess_type(path)[0] or "application/octet-stream"


def _read_bytes(path: str) -> bytes:
    with open(path, "rb") as f:
        return f.read()


def pdf_to_text(path: str) -> str:
    text_parts = []
    with pdfplumber.open(path) as pdf:
        for page in pdf.pages:
            text_parts.append(page.extract_text() or "")
    return "\n".join(text_parts).strip()


def extract_content(path: str, file_type: str) -> ExtractedContent:
    if file_type in ("image", "audio"):
        return ExtractedContent(file_type=file_type, media=_read_bytes(path), mime_type=_mime_for(path))

    if file_type == "pdf":
        try:
            text = pdf_to_text(path)
        except Exception as e:
            logger.error("Error extracting text from pdf %s: %s", path, e)
            text = ""
        if len(text) >= 40:
            return ExtractedContent(file_type="pdf", text=text)
        # Scanned / image-only PDF: let the multimodal model read it.
        return ExtractedContent(
            file_type="pdf", text=text, media=_read_bytes(path), mime_type="application/pdf"
        )

    if file_type == "text":
        with open(path, "r", encoding="utf-8", errors="replace") as f:
            return ExtractedContent(file_type="text", text=f.read())

    raise ValueError("Unsupported file type")
