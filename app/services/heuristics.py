"""
Deterministic, keyword-based fallback used when Gemini is unavailable
(no API key, invalid key, quota exhausted, or no network). It keeps the
platform usable end-to-end; results are tagged ai_mode="offline-heuristic".
"""

import re

from app.services.extractor import ExtractedContent

_CLUSTER_KEYWORDS = {
    "Health": ["injur", "casualt", "medic", "hospital", "disease", "outbreak", "trauma", "doctor",
               "fever", "cholera", "dead", "death", "bleed", "wound", "ambulance", "sick", "patient"],
    "WASH": ["water", "sanitation", "sewer", "sewage", "toilet", "latrine", "hygiene", "contamina",
             "drinking", "handpump", "flood", "drain", "borewell", "garbage", "waste", "litter", "lake"],
    "Protection": ["violence", "abuse", "exploit", "child", "women", "elderly", "missing", "fire",
                   "crowd", "security", "theft", "harass", "displac", "evacuat", "collapse", "trapped"],
    "Education": ["school", "student", "teacher", "classroom", "education", "learning", "books", "tuition", "tutor"],
    "Food Security": ["food", "ration", "hungry", "hunger", "meal", "malnutrition", "kitchen", "groceries", "starv"],
    "Shelter": ["roof", "shelter", "homeless", "house", "home", "tarpaulin", "tent", "blanket", "leaking"],
    "Logistics": ["road", "pothole", "bridge", "transport", "truck", "vehicle", "power", "electricity", "streetlight",
                  "generator", "deliver", "fuel"],
}

_SEVERITY_WORDS = ["critical", "severe", "collapse", "dead", "death", "fatal", "casualt", "trapped",
                   "outbreak", "massive", "emergency", "fire", "explosion", "stampede", "flood",
                   "contamina", "diarrh", "cholera", "injur", "casualt"]
_URGENCY_WORDS = ["immediate", "urgent", "now", "asap", "rapid", "spreading", "within hours", "tonight",
                  "rising", "escalat"]
_VULNERABLE_WORDS = ["child", "children", "elderly", "pregnant", "disabled", "infant", "women",
                     "refugee", "slum", "camp", "homeless", "poor"]


def _count(text: str, words: list[str]) -> int:
    # Only at the start of a word: "now" shouldn't be found in "know".
    return sum(1 for w in words if re.search(rf"\b{re.escape(w)}", text, re.I))


def _score(text: str, words: list[str], base: int) -> int:
    return max(0, min(10, base + 2 * _count(text, words)))


def _guess_location(text: str) -> str:
    m = re.search(r"(?:location|site|area|place)\s*[:\-]\s*([^\n.,;]{3,60})", text, re.I)
    if m:
        return m.group(1).strip()
    m = re.search(r"\b(?:at|in|near)\s+([A-Z][\w']+(?:\s+[A-Z0-9][\w']+){0,4})", text)
    return m.group(1).strip() if m else "Not clear"


def classify(text: str) -> str:
    scores = {c: _count(text, kws) for c, kws in _CLUSTER_KEYWORDS.items()}
    best = max(scores, key=scores.get)
    return best if scores[best] > 0 else "Health"


def extract(content: ExtractedContent, extra_context: str = "") -> dict:
    text = content.text.strip()
    if not text:
        kind = {"image": "a photo", "audio": "a voice recording", "pdf": "a scanned document"}.get(
            content.file_type, "a file"
        )
        text = f"Field report submitted as {kind}. Automatic transcription requires the Gemini API."
    extra_context = re.sub(r"^Reported location: .*\n?", "", extra_context)  # shown on its own
    if extra_context.strip():
        text = f"{text}\n\nUploader notes: {extra_context}"
    first_line = next((l.strip() for l in text.splitlines() if l.strip()), "Field report")
    return {
        "location": _guess_location(text),
        "category": first_line[:60],
        "field_observations": {},
        "raw_transcription": text[:4000],
        "context": "Processed offline (Gemini unavailable) — scores are keyword-based estimates.",
    }


def assess(text: str) -> dict:
    cluster = classify(text)
    severity = _score(text, _SEVERITY_WORDS, 4)
    urgency = _score(text, _URGENCY_WORDS, 4)
    vulnerability = _score(text, _VULNERABLE_WORDS, 4)
    gaps = {
        "Health": "Medical personnel and supplies on site need to be confirmed.",
        "WASH": "Safe drinking water and sanitation access need to be secured.",
        "Protection": "Safety of vulnerable people at the site needs to be ensured.",
        "Education": "Continuity of learning for affected children needs to be restored.",
        "Food Security": "Regular meals or rations for affected households need to be arranged.",
        "Shelter": "Safe, dry shelter for affected households needs to be arranged.",
        "Logistics": "Access, transport or supplies for the area need to be restored.",
    }
    return {
        "cluster": cluster,
        "severity": severity,
        "urgency": urgency,
        "vulnerability": vulnerability,
        "certainty": 3,
        "gap_analysis": gaps[cluster],
        "priority_reasoning": (
            f"Keyword-based estimate (offline mode): classified as {cluster}; "
            f"severity {severity}/10, urgency {urgency}/10, vulnerability {vulnerability}/10."
        ),
    }


def brief(report: dict, team: list[dict]) -> dict:
    cluster = report.get("un_cluster") or "Health"
    location = report.get("location") or "the incident site"
    lead = next((v for v in team if v.get("team_role") == "Lead"), team[0] if team else None)
    actions = [
        f"Dispatch {lead['name']} as team lead to {location}." if lead else f"Assign a {cluster} lead to {location}.",
        f"Address the reported gap: {report.get('gap_analysis') or 'verify needs on the ground'}",
        "Confirm situation details with the reporting field worker and update the report.",
    ]
    strategy = (
        " → ".join(
            f"{v.get('name')} ({v.get('team_role')}"
            + (f", {v['distance_km']} km)" if v.get("distance_km") is not None else ")") for v in team
        )
        if team
        else "No volunteers available under the workload limit."
    )
    return {
        "actions": actions,
        "resource_gaps": report.get("gap_analysis") or "Not enough information to determine gaps.",
        "deployment_strategy": f"Suggested order: {strategy}.",
        "source": "offline-heuristic",
    }
