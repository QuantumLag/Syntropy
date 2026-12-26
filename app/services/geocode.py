"""
Turns place names into coordinates with OpenStreetMap's Nominatim.

Nothing is ever guessed: when a name can't be found, or only matches something as
broad as a state or several places far apart, the record has no coordinates and the app says so. Only the place
name is sent. Set GEOCODER_URL to use another Nominatim server, or to "off".
"""

import json
import logging
import math
import os
import threading
import time
import urllib.error
import urllib.parse
import urllib.request

from app.services import firebase_service
from app.services.matcher_service import _haversine_km

logger = logging.getLogger(__name__)

_DEFAULT_URL = "https://nominatim.openstreetmap.org/search"
_TOO_BROAD = {"continent", "country", "state", "region", "state_district", "province", "ocean", "sea"}
_TOWNS = {"city", "town", "municipality"}
_LOCALITIES = {"suburb", "neighbourhood", "quarter", "village", "hamlet", "city_district", "borough", "residential"}
_NOT_A_PLACE = {"", "not clear", "unknown", "n/a", "none", "not given", "location not given"}

_request_lock = threading.Lock()  # Nominatim allows one request per second
_last_request = 0.0
_cache: dict[str, dict | None] = {}


class GeocoderUnavailable(RuntimeError):
    """The service couldn't be reached, which says nothing about the place."""


def _search(query: str, towns_only: bool = False, near: dict | None = None) -> list[dict]:
    """Matches for the query, best first. Raises GeocoderUnavailable."""
    global _last_request
    url = os.getenv("GEOCODER_URL") or _DEFAULT_URL
    params = {"q": query, "format": "jsonv2", "limit": 6}
    if towns_only:
        params["featureType"] = "settlement"
    if near:  # a preference, not a limit
        dlat = near["radius_km"] / 111
        dlon = dlat / max(0.2, math.cos(math.radians(near["latitude"])))
        lat, lon = near["latitude"], near["longitude"]
        params["viewbox"] = f"{lon - dlon:.3f},{lat + dlat:.3f},{lon + dlon:.3f},{lat - dlat:.3f}"
    if os.getenv("GEOCODER_COUNTRY"):
        params["countrycodes"] = os.environ["GEOCODER_COUNTRY"].lower()
    request = urllib.request.Request(
        f"{url}?{urllib.parse.urlencode(params)}",
        headers={"User-Agent": "Syntropy-NGO-app/1.0", "Accept-Language": "en"},
    )
    with _request_lock:
        time.sleep(max(0.0, _last_request + 1.1 - time.monotonic()))
        try:
            with urllib.request.urlopen(request, timeout=8) as r:
                return list(json.load(r))
        except (urllib.error.URLError, OSError, ValueError) as e:
            raise GeocoderUnavailable(str(e)) from e
        finally:
            _last_request = time.monotonic()


def _ambiguous(best: dict, others: list[dict]) -> bool:
    """"Sector 14" exists in many cities; only pick one when it clearly stands out."""
    for o in others:
        km = _haversine_km(float(best["lat"]), float(best["lon"]), float(o["lat"]), float(o["lon"]))
        if km > 50 and float(o.get("importance") or 0) > 0.6 * float(best.get("importance") or 0):
            return True
    return False


def _town_in_district(place: str, district: dict) -> list[dict]:
    """"Amreli, Gujarat" finds the district first; people nearly always mean the town it's named after."""
    name = str(district.get("name") or "").lower()
    box = [float(x) for x in district.get("boundingbox") or []]
    if not name or len(box) != 4 or "district" in place.lower():
        return []
    south, north, west, east = box
    return [
        h for h in _search(place, towns_only=True)
        if (h.get("addresstype") or h.get("type")) in _TOWNS
        and str(h.get("name") or "").lower() == name
        and south <= float(h["lat"]) <= north and west <= float(h["lon"]) <= east
    ]


def _working_area() -> dict | None:
    from app.services import organisation

    org = organisation.get()
    return org if org["radius_km"] else None


def _inside(area: dict, hits: list[dict]) -> bool:
    return bool(hits) and _haversine_km(
        area["latitude"], area["longitude"], float(hits[0]["lat"]), float(hits[0]["lon"])) <= area["radius_km"]


def _nearby(place: str, area: dict, elsewhere: list[dict]) -> dict | None:
    """The match in the organisation's own area, unless a well-known place elsewhere is likelier.

    "Mysuru" means the city, even if a shop here has that name. "Whitefield" means the
    suburb here, even though there are larger towns called that abroad."""
    fame = float(elsewhere[0].get("importance") or 0) if elsewhere else 0
    if fame >= 0.5:
        return None
    here = [h for h in _search(place, near=area) if _inside(area, [h])]
    suburbs = [h for h in here if (h.get("addresstype") or h.get("type")) in _TOWNS | _LOCALITIES]
    if suburbs:
        return suburbs[0]
    return here[0] if here and fame < 0.4 else None


def lookup(place: str, anywhere: bool = False) -> dict | None:
    """{latitude, longitude, match} or None when there's no trustworthy match.

    Places in the organisation's own area come first, unless `anywhere` is set."""
    place = " ".join((place or "").split())[:200]
    key = place.lower()
    if key in _NOT_A_PLACE or not any(c.isalpha() for c in key):
        return None
    if (os.getenv("GEOCODER_URL") or "").lower() == "off":
        return None
    area = None if anywhere else _working_area()
    cache_key = f"{key}|{area['latitude']},{area['longitude']},{area['radius_km']}" if area else key
    if cache_key in _cache:
        return _cache[cache_key]
    hits, local = _search(place), False
    if area:
        local = _inside(area, hits)
        if not local and (nearby := _nearby(place, area, hits)):
            hits, local = [nearby], True
    if hits and hits[0].get("addresstype") == "state_district":
        hits = _town_in_district(place, hits[0])
    hit = hits[0] if hits else {}
    found = None
    if hit and (hit.get("addresstype") or hit.get("type")) not in _TOO_BROAD and (local or not _ambiguous(hit, hits[1:])):
        found = {
            "latitude": float(hit["lat"]),
            "longitude": float(hit["lon"]),
            "match": str(hit.get("display_name") or place),
        }
    if len(_cache) > 5000:
        _cache.clear()
    _cache[cache_key] = found
    return found


def location_fields(place: str) -> dict:
    """Fields to store on a report or volunteer that has no exact position."""
    unknown = {"latitude": None, "longitude": None, "location_source": None, "location_match": None}
    try:
        hit = lookup(place)
    except GeocoderUnavailable as e:
        logger.warning("Place lookup unavailable: %s", e)
        return {**unknown, "location_lookup": "pending"}
    if hit is None:
        return {**unknown, "location_lookup": "not_found"}
    return {
        "latitude": hit["latitude"], "longitude": hit["longitude"],
        "location_source": "place_name", "location_match": hit["match"], "location_lookup": "done",
    }


# -- Catching up on lookups that had to wait (no internet, large imports) ----------
_worker_lock = threading.Lock()
_retry_at = 0.0


def resolve_pending() -> None:
    """Start a background pass unless one is running or the service was just down."""
    if time.monotonic() < _retry_at or not _worker_lock.acquire(blocking=False):
        return
    ws = firebase_service.workspace()
    threading.Thread(target=_resolve, args=(ws,), daemon=True, name="geocode").start()


def _resolve(ws: str) -> None:
    global _retry_at
    try:
        with firebase_service.pinned_workspace(ws):
            db = firebase_service.get_db()
            for col in ("reports", "volunteers"):
                for doc in list(db.collection(col).stream()):
                    data = doc.to_dict() or {}
                    if data.get("location_lookup") != "pending":
                        continue
                    fields = location_fields(data.get("location") or "")
                    if fields["location_lookup"] == "pending":
                        _retry_at = time.monotonic() + 120
                        return
                    # Someone may have set or changed the place in the meantime.
                    now = doc.reference.get()
                    current = now.to_dict() or {}
                    if (now.exists and current.get("location_lookup") == "pending"
                            and current.get("location") == data.get("location")):
                        doc.reference.update(fields)
    except Exception:
        logger.exception("Background place lookup failed")
        _retry_at = time.monotonic() + 120
    finally:
        _worker_lock.release()
