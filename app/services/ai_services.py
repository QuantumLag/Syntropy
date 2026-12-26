import json
import logging
import threading
from typing import Any

from app.config import GEMINI_API_KEY, MODEL_NAME
from app.services.extractor import ExtractedContent
from app.services.matcher_service import CLUSTERS
from app.utils.reference_loader import get_cluster_standard, load_few_shot_examples

logger = logging.getLogger(__name__)

VALID_CLUSTERS = CLUSTERS


class AIUnavailableError(RuntimeError):
    """Raised when Gemini cannot be reached (no key, bad key, quota, network)."""


_CLASSIFY_PROMPT = """\
You are a humanitarian aid classification engine.

Read the field report below and identify which ONE cluster it belongs to.
You MUST choose from this list ONLY:
  - WASH: drinking water, toilets, sewage, drains, garbage, polluted lakes
  - Health: illness, injuries, medicines, clinics, disease risk
  - Education: schools, teachers, learning materials, tuition
  - Food Security: hunger, rations, midday meals, community kitchens
  - Shelter: damaged or unsafe homes, people without a roof, rain protection
  - Protection: violence, missing or trapped people, unsafe places, children or elderly at risk
  - Logistics: blocked or broken roads, transport, power, supplies that can't be delivered

Respond with ONLY the cluster name — no punctuation, no explanation.

FIELD REPORT:
{report_text}
"""

_RAG_ASSESSMENT_PROMPT = """\
You are a humanitarian scoring assistant using evidence-based assessment.

## Cluster Standard
{cluster_standard}

## Calibration Examples (use as a scoring scale)
{few_shot_examples}

## Field Report to Assess
{report_text}

## Task
Compare the field report against the Cluster Standard above.
Using the calibration examples as a reference scale, extract FOUR scores (each 0-10):
  - severity     : How severe is the current situation?
  - urgency      : How urgently does this require intervention?
  - vulnerability: How vulnerable is the affected population?
  - certainty    : How certain / well-evidenced is the information in the report?

Also provide:
  - gap_analysis: 1 sentence identifying the most critical unmet need.
  - priority_reasoning: 1-2 sentences explaining why the scores are what they are.

Return ONLY a raw JSON object with this structure:

{{
  "cluster": "<cluster name>",
  "severity": <0-10>,
  "urgency": <0-10>,
  "vulnerability": <0-10>,
  "certainty": <0-10>,
  "gap_analysis": "<one sentence>",
  "priority_reasoning": "<one or two sentences>"
}}
"""

_EXTRACTION_PROMPT = """\
You are processing a raw NGO field report. The input may be typed text, a photo of
handwritten notes or a damaged site, a voice recording, or a document.

Analyze the input and extract key metrics. Focus strictly on Extraction and Categorization.

Output MUST be valid JSON matching this schema:
{
    "location": "string",
    "category": "string",
    "field_observations": {},
    "raw_transcription": "string",
    "context": "string",
    "latitude": number or null,
    "longitude": number or null
}

Rules:
- "raw_transcription": a faithful transcription of any text/speech in the input. If the
  input is a photo with no text, write a factual description of what the photo shows.
- Group any non-core data (people affected, time elapsed, resources seen...) into
  "field_observations" as key-value pairs. If none, set it to {}.
- "location": the place as precisely as the input gives it, with the town, district or
  state if stated. Never add places the input does not mention.
- "latitude"/"longitude": ONLY if coordinates are written or spoken in the input;
  never estimate them. Otherwise null.
- Use "Not clear" for any missing mandatory string fields.
- Return ONLY the JSON object.
"""


# ---------------------------------------------------------------------------
# Gemini transport
# ---------------------------------------------------------------------------
_client = None
_client_lock = threading.Lock()
_last_error: str | None = None


def ai_status() -> dict:
    """Reports whether the last Gemini call succeeded (for /health)."""
    if not GEMINI_API_KEY:
        return {"ai": "offline-heuristic", "ai_error": "GEMINI_API_KEY is not set"}
    if _last_error:
        e = _last_error.lower()
        if "429" in e or "exhausted" in e:
            text = "Gemini's usage limit is reached. It resets by itself, or add billing to the key for a higher limit."
        elif "api key" in e or "api_key" in e or "403" in e:
            text = "Google doesn't accept the Gemini key. Check GEMINI_API_KEY on the server."
        elif temporary_problem():
            text = "Gemini can't be reached right now."
        else:
            text = "Gemini couldn't process the last request."
        return {"ai": "offline-heuristic", "ai_error": text}
    return {"ai": "gemini", "ai_error": None}


def temporary_problem() -> bool:
    """The last failure had to do with quota, the key or the connection, not with the report."""
    e = (_last_error or "").lower()
    return any(s in e for s in ("429", "exhausted", "quota", "500", "502", "503", "504", "unavailable", "api key",
                                "api_key", "401", "403", "timed out", "timeout", "getaddrinfo", "connect", "ssl"))


def _get_client():
    global _client
    # Without the lock, simultaneous first requests each make a client, and the
    # discarded ones are closed while still in use.
    with _client_lock:
        if _client is None:
            from google import genai
            from google.genai import types

            # JSON mode is only offered on v1beta.
            _client = genai.Client(
                api_key=GEMINI_API_KEY, http_options=types.HttpOptions(api_version="v1beta")
            )
        return _client


def _call_gemini(contents: Any, json_mode: bool = False) -> str:
    """Call Gemini. `contents` is a prompt string or a list of strings / Parts."""
    if not GEMINI_API_KEY:
        raise AIUnavailableError("GEMINI_API_KEY is not set")

    from google.genai import types

    global _last_error
    config = types.GenerateContentConfig(response_mime_type="application/json") if json_mode else None
    try:
        response = _get_client().models.generate_content(
            model=MODEL_NAME, contents=contents, config=config
        )
    except Exception as exc:  # network, auth, quota, model errors
        _last_error = str(exc)[:300]
        raise AIUnavailableError(f"Gemini request failed: {exc}") from exc
    _last_error = None
    return response.text or ""


def _media_part(content: ExtractedContent):
    from google.genai import types

    return types.Part.from_bytes(data=content.media, mime_type=content.mime_type)


def _parse_json(raw: str) -> dict:
    text = (raw or "").strip()
    if text.startswith("```"):
        text = "\n".join(l for l in text.splitlines() if not l.strip().startswith("```")).strip()
    try:
        data = json.loads(text)
    except json.JSONDecodeError:
        start, end = text.find("{"), text.rfind("}")
        if start == -1 or end <= start:
            raise ValueError(f"AI returned non-JSON: {raw[:200]}")
        data = json.loads(text[start : end + 1])
    if isinstance(data, list) and data and isinstance(data[0], dict):
        data = data[0]
    if not isinstance(data, dict):
        raise ValueError("AI response must be a JSON object")
    return data


# ---------------------------------------------------------------------------
# Pipeline steps
# ---------------------------------------------------------------------------
def generate_response(content: ExtractedContent, extra_context: str = "") -> str:
    """Step 1 — extraction. Works for text and for media (image/audio/scanned PDF)."""
    prompt = _EXTRACTION_PROMPT
    if extra_context:
        prompt += f"\n\nADDITIONAL CONTEXT FROM THE UPLOADER:\n{extra_context}"
    if content.has_media:
        parts = [prompt]
        if content.text:
            parts.append("TEXT EXTRACTED SO FAR:\n" + content.text)
        parts.append(_media_part(content))
        return _call_gemini(parts, json_mode=True)
    return _call_gemini(prompt + "\n\nINPUT:\n" + content.text, json_mode=True)


def classify_report(report_text: str) -> str:
    raw = _call_gemini(_CLASSIFY_PROMPT.format(report_text=report_text))
    raw = raw.strip().strip(".,;:!? \n`*")
    for valid in VALID_CLUSTERS:
        if valid.upper() == raw.upper():
            return valid
    for valid in VALID_CLUSTERS:  # tolerate "Cluster: WASH" etc.
        if valid.upper() in raw.upper():
            return valid
    logger.warning("Unexpected cluster '%s'. Defaulting to 'Health'.", raw)
    return "Health"


def rag_assess_report(report_text: str, cluster: str) -> dict:
    prompt = _RAG_ASSESSMENT_PROMPT.format(
        cluster_standard=json.dumps(get_cluster_standard(cluster), indent=2),
        few_shot_examples=json.dumps(load_few_shot_examples(), indent=2),
        report_text=report_text,
    )
    data = _parse_json(_call_gemini(prompt, json_mode=True))
    data["cluster"] = cluster if data.get("cluster") not in VALID_CLUSTERS else data["cluster"]
    return data


def hybrid_rag_pipeline(report_text: str) -> dict:
    cluster = classify_report(report_text)
    logger.info("Report classified as cluster: %s", cluster)
    rag_result = rag_assess_report(report_text, cluster)
    logger.info("RAG assessment complete: %s", rag_result)
    return rag_result


def generate_strategic_brief(report_data: dict, team: list[dict]) -> dict:
    """One call that produces the briefing shown in the dashboard's detail drawer."""
    slim_report = {
        k: report_data.get(k)
        for k in (
            "location", "category", "un_cluster", "raw_transcription", "context",
            "gap_analysis", "priority_score", "priority_breakdown", "field_observations",
        )
    }
    slim_team = [
        {k: v.get(k) for k in ("name", "specialty", "experience_level", "distance_km", "team_role", "available_assets")}
        for v in team
    ]
    prompt = f"""
You are a Strategic NGO Coordinator reviewing a prioritized field incident.

INCIDENT:
{json.dumps(slim_report, default=str, indent=2)}

PROPOSED TEAM (ordered by proximity, with assigned roles):
{json.dumps(slim_team, default=str, indent=2)}

Return ONLY a JSON object:
{{
  "actions": ["<immediate action 1>", "<immediate action 2>", "<immediate action 3>"],
  "resource_gaps": "<1-2 sentences on critical missing resources or skills>",
  "deployment_strategy": "<max 80 words: who goes first and why, referencing distance, specialty fit and assets; sequencing for the team>"
}}

Constraints: use ONLY the data provided; be concise and actionable.
"""
    data = _parse_json(_call_gemini(prompt, json_mode=True))
    actions = [str(a) for a in (data.get("actions") or []) if a][:3]
    return {
        "actions": actions,
        "resource_gaps": str(data.get("resource_gaps") or ""),
        "deployment_strategy": str(data.get("deployment_strategy") or ""),
        "source": "gemini",
    }
