import json
import logging
from pathlib import Path
from typing import Any

logger = logging.getLogger(__name__)

_REPO_ROOT = Path(__file__).resolve().parents[2]
_REF_DIR = _REPO_ROOT / "reference_data"

_STANDARDS_PATH = _REF_DIR / "humanitarian_standards.json"
_FEW_SHOT_PATH  = _REF_DIR / "few_shot_examples.json"

_standards_cache: dict[str, Any] | None = None
_few_shot_cache:  list[dict]     | None = None


def load_humanitarian_standards() -> dict[str, Any]:
    global _standards_cache
    if _standards_cache is None:
        if not _STANDARDS_PATH.exists():
            raise FileNotFoundError(f"humanitarian_standards.json not found at {_STANDARDS_PATH}")
        with _STANDARDS_PATH.open("r", encoding="utf-8") as fh:
            _standards_cache = json.load(fh)
    return _standards_cache


def load_few_shot_examples() -> list[dict]:
    global _few_shot_cache
    if _few_shot_cache is None:
        if not _FEW_SHOT_PATH.exists():
            raise FileNotFoundError(f"few_shot_examples.json not found at {_FEW_SHOT_PATH}")
        with _FEW_SHOT_PATH.open("r", encoding="utf-8") as fh:
            _few_shot_cache = json.load(fh)
    return _few_shot_cache


def get_cluster_standard(cluster: str) -> dict[str, Any]:
    standards = load_humanitarian_standards()
    if cluster in standards:
        return standards[cluster]
    for key, value in standards.items():
        if key.lower() == cluster.lower():
            return value
    raise KeyError(f"Cluster '{cluster}' not found. Available: {list(standards.keys())}")
