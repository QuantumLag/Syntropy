import json
import logging
from importlib import import_module
from typing import Any

from app.config import GEMINI_API_KEY, MODEL_NAME
from app.utils.reference_loader import get_cluster_standard, load_few_shot_examples

logger = logging.getLogger(__name__)

VALID_CLUSTERS = ["WASH", "Education", "Health", "Protection"]

_CLASSIFY_PROMPT = """\
You are a humanitarian aid classification engine.

Read the field report below and identify which ONE cluster it belongs to.
You MUST choose from this list ONLY:
  - WASH
  - Education
  - Health
  - Protection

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

Also provide a 1-sentence gap_analysis identifying the most critical unmet need.

CRITICAL INSTRUCTION: Return ONLY a raw JSON object. Do not use Markdown formatting or backticks.
The output must start with '{{' and end with '}}'. Example structure:

{{
  "cluster": "<cluster name>",
  "severity": <0-10>,
  "urgency": <0-10>,
  "vulnerability": <0-10>,
  "certainty": <0-10>,
  "gap_analysis": "<one sentence>"
}}
"""


_LEGACY_EXTRACTION_PROMPT = """\
Analyze the input and extract key metrics. Focus strictly on Extraction and Categorization.

Output MUST be valid JSON matching this schema:
{
    "location": "string",
    "category": "string",
    "field_observations": {},
    "raw_transcription": "string",
    "context": "string"
}

Rules:
- Group any non-core data into "field_observations" as key-value pairs.
- If no extra data exists, set "field_observations" to {}.
- Use "Not clear" for any missing mandatory string fields.
- Return ONLY the JSON object.
"""


def _call_gemini(prompt: str, json_mode: bool = False) -> str:
    if not GEMINI_API_KEY:
        raise ValueError("GEMINI_API_KEY is not set")

    legacy = _load_legacy_sdk()
    if legacy is not None:
        configure = getattr(legacy, "configure")
        model_class = getattr(legacy, "GenerativeModel")
        configure(api_key=GEMINI_API_KEY)
        generation_config = {"response_mime_type": "application/json"} if json_mode else {}
        model = model_class(MODEL_NAME, generation_config=generation_config)
        return model.generate_content(prompt).text

    from google import genai as google_genai
    from google.genai import types

    client = google_genai.Client(api_key=GEMINI_API_KEY)
    config = types.GenerateContentConfig(
        response_mime_type="application/json"
    ) if json_mode else None
    response = client.models.generate_content(
        model=MODEL_NAME,
        contents=prompt,
        config=config,
    )
    return response.text or ""


def _load_legacy_sdk() -> Any | None:
    try:
        module = import_module("google.generativeai")
    except ModuleNotFoundError:
        return None
    if hasattr(module, "configure") and hasattr(module, "GenerativeModel"):
        return module
    return None


def classify_report(report_text: str) -> str:
    prompt = _CLASSIFY_PROMPT.format(report_text=report_text)
    try:
        raw = _call_gemini(prompt).strip().strip(".,;:!? \n").title()
        for valid in VALID_CLUSTERS:
            if valid.upper() == raw.upper():
                return valid
        logger.warning("Unexpected cluster '%s'. Defaulting to 'Health'.", raw)
        return "Health"
    except Exception as exc:
        logger.error("classify_report failed: %s", exc)
        return "Health"


def rag_assess_report(report_text: str, cluster: str) -> dict:
    cluster_standard = get_cluster_standard(cluster)
    few_shot_examples = load_few_shot_examples()

    prompt = _RAG_ASSESSMENT_PROMPT.format(
        cluster_standard=json.dumps(cluster_standard, indent=2),
        few_shot_examples=json.dumps(few_shot_examples, indent=2),
        report_text=report_text,
    )

    raw = _call_gemini(prompt, json_mode=True)
    text = raw.strip()
    if text.startswith("```"):
        text = "\n".join(l for l in text.splitlines() if not l.strip().startswith("```")).strip()

    try:
        data = json.loads(text)
    except json.JSONDecodeError:
        start, end = text.find("{"), text.rfind("}")
        if start != -1 and end > start:
            data = json.loads(text[start: end + 1])
        else:
            raise ValueError(f"RAG assessment returned non-JSON: {raw[:200]}")

    data.setdefault("cluster", cluster)
    return data


def hybrid_rag_pipeline(report_text: str) -> dict:
    cluster = classify_report(report_text)
    logger.info("Report classified as cluster: %s", cluster)
    rag_result = rag_assess_report(report_text, cluster)
    logger.info("RAG assessment complete: %s", rag_result)
    return rag_result


def generate_response(content) -> str:
    return _call_gemini(_LEGACY_EXTRACTION_PROMPT + "\n\nINPUT:\n" + str(content), json_mode=True)


def generate_strategic_brief(report_data: dict, volunteers: list) -> str:
    briefing_prompt = f"""
    As a Strategic NGO Coordinator, review this prioritized report and the list of available volunteers.

    REPORT DATA:
    {report_data}

    AVAILABLE VOLUNTEERS:
    {volunteers}

    Provide a professional briefing covering:
    1. Resource Gaps: What critical resources or skills are missing for this specific incident?
    2. Recommended Volunteer Matches: Which specific volunteers from the list are best suited for this, and why?
    3. Immediate Next Steps for the Admin: What are the first 3 actions the admin should take?

    Constraints:
    - Use ONLY the data provided above.
    - Be concise and actionable.
    """
    return _call_gemini(briefing_prompt)


def generate_deployment_strategy(incident: dict, matched_volunteers: list[dict], gap_analysis: str) -> str:
    strategy_prompt = f"""
    You are a humanitarian operations command coordinator.

    INCIDENT:
    {incident}

    GAP ANALYSIS:
    {gap_analysis}

    TOP VOLUNTEER MATCHES (ordered by proximity):
    {matched_volunteers}

    Write a concise Deployment Strategy that:
    1. Explains which volunteer should be assigned first and why.
    2. References distance, specialty fit, and relevant assets.
    3. Suggests immediate sequencing for all 3 volunteers.

    Constraints:
    - Keep it practical and actionable.
    - Use only the provided data.
    - Max 120 words.
    """
    return _call_gemini(strategy_prompt)