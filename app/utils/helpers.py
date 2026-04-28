import logging

from app.services.ai_services import generate_response, hybrid_rag_pipeline
from app.services.validator import validate_response
from app.utils.scoring import calculate_priority_score

logger = logging.getLogger(__name__)


def generate_with_retry(content, retries: int = 3) -> dict:
    report_text = content if isinstance(content, str) else str(content)

    for attempt in range(1, retries + 1):
        try:
            raw_response = generate_response(content)
            base_result = validate_response(raw_response)

            if isinstance(base_result, dict):
                logger.warning(
                    "Attempt %d/%d: extraction failed — %s",
                    attempt, retries, base_result.get("details", "unknown error"),
                )
                continue

            merged = base_result.model_dump()

            try:
                rag = hybrid_rag_pipeline(report_text)

                severity      = int(rag.get("severity", 0))
                urgency       = int(rag.get("urgency", 0))
                vulnerability = int(rag.get("vulnerability", 0))
                cluster       = rag.get("cluster", "Health")

                merged["un_cluster"]   = cluster
                merged["gap_analysis"] = rag.get("gap_analysis")
                merged["certainty"]    = int(rag.get("certainty", 0))
                merged["priority_breakdown"] = {
                    "severity":      severity,
                    "urgency":       urgency,
                    "vulnerability": vulnerability,
                }
                merged["priority_score"] = calculate_priority_score(
                    severity, urgency, vulnerability, cluster
                )

                logger.info(
                    "Scored — cluster: %s | S:%s U:%s V:%s → priority: %s",
                    cluster, severity, urgency, vulnerability, merged["priority_score"],
                )

            except Exception as rag_exc:
                logger.error(
                    "Attempt %d/%d: RAG/scoring failed — %s. Persisting base result.",
                    attempt, retries, rag_exc,
                )

            return merged

        except Exception as exc:
            logger.error("Attempt %d/%d unexpected error: %s", attempt, retries, exc)

    return {"error": "Failed after retries"}