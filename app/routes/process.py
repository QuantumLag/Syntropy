import logging
from datetime import datetime, timezone

from app.services.extractor import extract_content
from app.services.firebase_service import get_db
from app.utils.helpers import generate_with_retry

logger = logging.getLogger(__name__)


def process_file(
    file_path: str,
    file_type: str,
    *,
    source_file: str = "",
    location: str = "",
    reported_by: str = "",
    notes: str = "",
    file_id: str | None = None,
    volunteer_id: str | None = None,
    report_id: str | None = None,
    captured_at: str | None = None,
    coordinates: tuple[float, float] | None = None,
) -> dict:
    """Extract → AI analysis → persist. Raises on failure (nothing is persisted)."""
    content = extract_content(file_path, file_type)

    extra_context = notes
    if location:
        extra_context = f"Reported location: {location}" + (f"\n{notes}" if notes else "")
    result = generate_with_retry(content, extra_context=extra_context)

    # Uploader-provided location wins when the AI couldn't determine one.
    if location and (not result.get("location") or result["location"] == "Not clear"):
        result["location"] = location

    # GPS from the phone beats anything guessed from the text.
    if coordinates:
        result["latitude"], result["longitude"] = coordinates
        result["location_source"] = "gps"

    result["status"] = "pending_review"
    result["briefing"] = None
    result["reported_by"] = reported_by or "Field worker"
    result["source_file"] = source_file
    result["source_file_id"] = file_id
    result["mission_updates"] = []
    if volunteer_id:
        result["reported_by_volunteer_id"] = volunteer_id
    now = datetime.now(timezone.utc).isoformat()
    result["created_at"] = captured_at or now
    result["received_at"] = now

    db = get_db()
    doc_ref = db.collection("reports").document(report_id) if report_id else db.collection("reports").document()
    doc_ref.set(result)

    if file_id:
        try:
            db.collection("raw_files").document(file_id).update(
                {"isProcessed": True, "linkedReportId": doc_ref.id}
            )
        except Exception as e:
            logger.warning("Could not link raw file %s to report: %s", file_id, e)

    logger.info(
        "Saved report %s — cluster: %s | score: %s | gap: %s",
        doc_ref.id, result.get("un_cluster"), result.get("priority_score"), result.get("gap_analysis"),
    )
    return {"report_id": doc_ref.id, "id": doc_ref.id, **result}
