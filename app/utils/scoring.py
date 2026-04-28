from app.config import NGO_MISSION

_EMERGENCY_CLUSTERS = {"WASH", "Health"}
_EMERGENCY_MULTIPLIER = 1.2


def calculate_priority_score(severity: int, urgency: int, vulnerability: int, cluster: str) -> float:
    base = (severity * 0.4) + (urgency * 0.4) + (vulnerability * 0.2)
    if cluster in _EMERGENCY_CLUSTERS and NGO_MISSION.strip().lower() == "emergency":
        base *= _EMERGENCY_MULTIPLIER
    return round(min(base, 10.0), 2)
