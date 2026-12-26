"""
Finishes reports that arrived while Gemini was unavailable or out of quota. They are
saved with keyword scoring at once, so nobody waits; this improves them later.
"""

import logging
import threading

from app.config import GEMINI_API_KEY
from app.services import geocode
from app.services.ai_services import temporary_problem
from app.services.extractor import extract_content
from app.services.firebase_service import get_db, pinned_workspace
from app.services.storage_service import StorageService, local_path
from app.utils.helpers import generate_with_retry

logger = logging.getLogger(__name__)
MAX_ATTEMPTS = 3  # only failures that are about the report itself count
_FIELDS = ("category", "un_cluster", "raw_transcription", "context", "field_observations", "gap_analysis",
           "priority_reasoning", "certainty", "priority_breakdown", "priority_score")
_running = threading.Lock()


def reanalyse(report_id: str) -> bool:
    """True when Gemini has now analysed it. Whatever a person has edited is left alone."""
    ref = get_db().collection("reports").document(report_id)
    before = ref.get().to_dict() or {}
    path = local_path(StorageService.get_file(before.get("source_file_id") or "") or {})
    if path is None:
        ref.update({"analysis_pending": False})
        return False
    intake = before.get("intake") or {}
    context = intake.get("notes") or ""
    if intake.get("location"):
        context = f"Reported location: {intake['location']}\n{context}".strip()
    kind = StorageService.get_file(before["source_file_id"]).get("fileType")
    result = generate_with_retry(extract_content(str(path), "text" if kind == "form" else kind), context, retries=1)

    doc = ref.get()  # the analysis takes a while; someone may have edited or deleted it
    if not doc.exists:
        return False
    now = doc.to_dict() or {}
    if result["ai_mode"] != "gemini":
        attempts = int(now.get("analysis_attempts") or 0) + (not temporary_problem())
        ref.update({"analysis_attempts": attempts, "analysis_pending": attempts < MAX_ATTEMPTS})
        return False
    edited = set(now.get("edited_fields") or [])
    changes = {k: result.get(k) for k in _FIELDS if k not in edited}
    if not intake.get("location") and "location" not in edited:
        changes["location"] = result.get("location")
        if now.get("location_source") not in ("gps", "map"):
            changes.update(geocode.location_fields(result.get("location") or ""))
    ref.update({**changes, "ai_mode": "gemini", "analysis_pending": False, "briefing": None})
    logger.info("Report %s analysed by Gemini", report_id)
    return True


def catch_up() -> None:
    """One pass over waiting reports; stops as soon as Gemini is unavailable again."""
    if not GEMINI_API_KEY or not _running.acquire(blocking=False):
        return
    try:
        with pinned_workspace("live"):  # the demo never uses up quota in the background
            waiting = [d.id for d in get_db().collection("reports").where("analysis_pending", "==", True).stream()]
            for report_id in waiting:
                if not reanalyse(report_id) and temporary_problem():
                    return
    except Exception:
        logger.exception("Catching up on analysis failed")
    finally:
        _running.release()
