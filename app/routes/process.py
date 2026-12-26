import re
import logging
from datetime import datetime, timezone

from app.services import activity, geocode
from app.services.extractor import extract_content
from app.services.firebase_service import get_db
from app.utils.helpers import generate_with_retry

logger = logging.getLogger(__name__)


def _written_in(result: dict) -> bool:
    lat, lng = result.get("latitude"), result.get("longitude")
    text = result.get("raw_transcription") or ""
    # Two decimals are about a kilometre; fewer could be any number in the text.
    return lat is not None and lng is not None and all(
        re.search(rf"(?<!\d){int(abs(c))}\.{int(abs(c) * 100 + 1e-6) % 100:02d}", text) for c in (lat, lng)
    )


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

    # What a person typed beats what the AI read.
    if location:
        result["location"] = location

    # GPS from the phone beats anything guessed from the text.
    # Coordinates from the AI only count if they were written in the report itself.
    if coordinates:
        result["latitude"], result["longitude"] = coordinates
        result.update(location_source="gps", location_lookup="done")
    elif _written_in(result):
        result.update(location_source="document", location_lookup="done")
    else:
        result.update(geocode.location_fields(result.get("location") or ""))

    # Kept so the analysis can be repeated later exactly as it was asked for.
    result["intake"] = {"location": location, "notes": notes}
    result["analysis_pending"] = result.get("ai_mode") != "gemini"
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
    activity.log("Reported an incident", result.get("location"), who=result["reported_by"])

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
