import logging

from app.services import heuristics
from app.services.ai_services import AIUnavailableError, generate_response, hybrid_rag_pipeline
from app.services.extractor import ExtractedContent
from app.services.validator import validate_response
from app.utils.scoring import calculate_priority_score

logger = logging.getLogger(__name__)


def _clamp_int(value, default: int = 0) -> int:
    try:
        return max(0, min(10, int(round(float(value)))))
    except (TypeError, ValueError):
        return default


def _extract(content: ExtractedContent, extra_context: str, retries: int) -> tuple[dict, str]:
    """Return (extraction dict, ai_mode)."""
    for attempt in range(1, retries + 1):
        try:
            result = validate_response(generate_response(content, extra_context))
            if isinstance(result, dict):
                logger.warning("Attempt %d/%d: extraction invalid — %s", attempt, retries, result.get("details"))
                continue
            return result.model_dump(), "gemini"
        except AIUnavailableError as exc:
            logger.warning("Gemini unavailable for extraction (%s). Using offline heuristics.", exc)
            break
        except Exception as exc:
            logger.error("Attempt %d/%d unexpected extraction error: %s", attempt, retries, exc)

    base = validate_response(heuristics.extract(content, extra_context))
    return base.model_dump(), "offline-heuristic"


def generate_with_retry(content: ExtractedContent, extra_context: str = "", retries: int = 3) -> dict:
    merged, ai_mode = _extract(content, extra_context, retries)

    report_text = "\n".join(
        s for s in (merged.get("raw_transcription"), merged.get("context"), content.text, extra_context)
        if s and s != "Not clear"
    ) or "No readable content."

    rag = None
    if ai_mode == "gemini":
        try:
            rag = hybrid_rag_pipeline(report_text)
        except Exception as exc:
            logger.error("RAG/scoring via Gemini failed — %s. Falling back to heuristics.", exc)
            ai_mode = "partial-heuristic"
    if rag is None:
        rag = heuristics.assess(report_text)

    severity = _clamp_int(rag.get("severity"))
    urgency = _clamp_int(rag.get("urgency"))
    vulnerability = _clamp_int(rag.get("vulnerability"))
    cluster = rag.get("cluster") or "Health"

    merged["un_cluster"] = cluster
    merged["gap_analysis"] = rag.get("gap_analysis")
    merged["priority_reasoning"] = rag.get("priority_reasoning")
    merged["certainty"] = _clamp_int(rag.get("certainty"))
    merged["priority_breakdown"] = {
        "severity": severity,
        "urgency": urgency,
        "vulnerability": vulnerability,
    }
    merged["priority_score"] = calculate_priority_score(severity, urgency, vulnerability, cluster)
    merged["ai_mode"] = ai_mode

    logger.info(
        "Scored [%s] — cluster: %s | S:%s U:%s V:%s → priority: %s",
        ai_mode, cluster, severity, urgency, vulnerability, merged["priority_score"],
    )
    return merged
