import logging

from app.services.extractor import extract_content
from app.services.firebase_service import get_db
from app.utils.helpers import generate_with_retry

logger = logging.getLogger(__name__)


def process_file(file_path: str, file_type: str) -> dict:
    try:
        content = extract_content(file_path, file_type)
        result = generate_with_retry(content)

        result["status"] = "pending_review"
        result["briefing"] = None

        db = get_db()
        _, doc_ref = db.collection("reports").add(result)

        logger.info(
            "Saved report %s — cluster: %s | score: %s | gap: %s",
            doc_ref.id,
            result.get("un_cluster"),
            result.get("priority_score"),
            result.get("gap_analysis"),
        )

        return {"report_id": doc_ref.id, **result}

    except Exception as e:
        logger.error("process_file failed: %s", e)
        return {"error": str(e)}