import json
from app.models.schema import NGOResponse, PriorityBreakdown


def validate_response(response_text) -> NGOResponse | dict:
    try:
        data = _extract_json_object(response_text)
        data = _normalize_schema(data)
        return NGOResponse(**data)
    except Exception as e:
        return {"error": "Invalid AI response", "details": str(e)}


def _extract_json_object(response_text) -> dict:
    if isinstance(response_text, dict):
        return response_text

    text = (response_text or "").strip()
    if not text:
        raise ValueError("Empty AI response")

    if text.startswith("```"):
        lines = [line for line in text.splitlines() if not line.strip().startswith("```")]
        text = "\n".join(lines).strip()

    try:
        return json.loads(text)
    except json.JSONDecodeError:
        start = text.find("{")
        end = text.rfind("}")
        if start == -1 or end == -1 or end <= start:
            raise
        return json.loads(text[start: end + 1])


def _normalize_schema(data: dict) -> dict:
    if not isinstance(data, dict):
        raise ValueError("AI response must be a JSON object")

    obs = data.get("field_observations") or {}
    if not isinstance(obs, dict):
        obs = {"notes": obs}

    def _num(v):
        try:
            return float(v) if v is not None else None
        except (TypeError, ValueError):
            return None

    lat, lng = _num(data.get("latitude")), _num(data.get("longitude"))
    if lat is None or lng is None or not (-90 <= lat <= 90 and -180 <= lng <= 180):
        lat = lng = None

    return {
        "latitude":          lat,
        "longitude":         lng,
        "location":          str(data.get("location") or "Not clear"),
        "category":          str(data.get("category") or "Not clear"),
        "field_observations":obs,
        "raw_transcription": str(data.get("raw_transcription") or "Not clear"),
        "context":           str(data.get("context") or ""),
        "un_cluster":        data.get("un_cluster"),
        "gap_analysis":      data.get("gap_analysis"),
        "certainty":         max(0, min(10, int(float(data["certainty"])))) if data.get("certainty") is not None else None,
        "priority_breakdown":data.get("priority_breakdown"),
        "priority_score":    float(data.get("priority_score") or 0.0),
    }