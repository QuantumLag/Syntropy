"""Volunteer records: personal passwords, validation and spreadsheet import."""

import csv
import io
import re
import unicodedata

from fastapi import HTTPException

from app.services import staff
from app.services.passwords import check_password, hash_password, new_password  # noqa: F401
from app.services.matcher_service import CLUSTERS, _cluster_specialty_match

_PRIVATE = ("password_hash", "session_version")
MAX_IMPORT_ROWS = 1000


def public(v: dict) -> dict:
    """A volunteer record that is safe to send to a client."""
    return {k: x for k, x in v.items() if k not in _PRIVATE}


# -- Records --------------------------------------------------------------------
def make_username(name: str, taken: set[str]) -> str:
    plain = unicodedata.normalize("NFKD", name).encode("ascii", "ignore").decode().lower()
    plain = re.sub(r"^(dr|mr|mrs|ms|prof)\.?\s+", "", plain.strip())
    words = re.findall(r"[a-z0-9]+", plain)
    base = words[0] if words else "volunteer"
    options = [base] + ([f"{base}.{words[-1]}"] if len(words) > 1 else [])
    for option in options:
        if option not in taken:
            return option
    n = 2
    while f"{base}{n}" in taken:
        n += 1
    return f"{base}{n}"


def taken_usernames(volunteers: list[dict]) -> set[str]:
    return {(v.get("username") or "").lower() for v in volunteers} | staff.usernames() | {"coordinator"}


def new_record(fields: dict, username: str, password: str) -> dict:
    return {
        "name": fields["name"], "username": username, "password_hash": hash_password(password),
        "session_version": 1, "phone": fields.get("phone") or "", "specialty": fields.get("specialty") or "",
        "experience_level": fields.get("experience_level") or "Beginner",
        "location": fields.get("location") or "", "languages": fields.get("languages") or [],
        "available_assets": fields.get("available_assets") or [], "latitude": None, "longitude": None,
        "missions_completed": 0, "active_missions": 0, "status": "available",
    }


# -- Spreadsheets -----------------------------------------------------------------
_HEADERS = {
    "name": ("name", "fullname", "volunteer", "volunteername"),
    "phone": ("phone", "phonenumber", "mobile", "mobilenumber", "contact", "contactnumber", "phoneno", "mobileno"),
    "specialty": ("skill", "skills", "specialty", "speciality", "expertise", "profession", "role"),
    "experience_level": ("experience", "experiencelevel", "level"),
    "location": ("area", "location", "base", "address", "place", "city", "village"),
    "languages": ("languages", "language", "languagesspoken"),
    "available_assets": ("equipment", "assets", "availableassets", "resources", "vehicle"),
}
TEMPLATE = (
    "Name,Phone,Skill,Experience,Area,Languages,Equipment\r\n"
    '"Example Person",+91 90000 00000,Health / Nursing,Expert,"Hebbal, Bengaluru","English, Hindi",First aid kit\r\n'
)


def _cell(v) -> str:
    if v is None:
        return ""
    if isinstance(v, float) and v.is_integer():
        v = int(v)  # Excel stores phone numbers as numbers
    return " ".join(str(v).split())


def split_list(text: str) -> list[str]:
    return [p.strip() for p in re.split(r"[,;|]", text or "") if p.strip()]


def experience(text: str) -> str:
    t = (text or "").lower()
    if any(w in t for w in ("expert", "professional", "senior", "advanced")):
        return "Expert"
    return "Intermediate" if "inter" in t or "medium" in t else "Beginner"


def _rows(data: bytes, filename: str) -> list[list[str]]:
    if filename.lower().endswith(".xlsx"):
        from openpyxl import load_workbook

        try:
            sheet = load_workbook(io.BytesIO(data), read_only=True, data_only=True).worksheets[0]
            return [[_cell(c) for c in row] for row in sheet.iter_rows(values_only=True, max_row=5000)]
        except Exception as e:
            raise HTTPException(status_code=400, detail="This Excel file can't be read.") from e
    if not filename.lower().endswith((".csv", ".txt")):
        raise HTTPException(status_code=400, detail="Use an Excel (.xlsx) or CSV file.")
    try:
        text = data.decode("utf-8-sig")
    except UnicodeDecodeError:
        text = data.decode("cp1252", errors="replace")
    first = text.split("\n", 1)[0]
    delimiter = max(",;\t", key=first.count)
    return [[_cell(c) for c in row] for row in csv.reader(io.StringIO(text), delimiter=delimiter)]


def parse_sheet(data: bytes, filename: str) -> list[dict]:
    """One dict per person. Raises 400 with a message the coordinator can act on."""
    rows = [r for r in _rows(data, filename) if any(r)]
    columns: dict[int, str] = {}
    for i, header in enumerate(rows[0] if rows else []):
        h = re.sub(r"[^a-z]", "", header.lower())
        for field, names in _HEADERS.items():
            if h in names and field not in columns.values():
                columns[i] = field
    if "name" not in columns.values():
        raise HTTPException(status_code=400, detail='The first row must have column titles, including "Name".')
    if len(rows) - 1 > MAX_IMPORT_ROWS:
        raise HTTPException(status_code=400, detail=f"Import up to {MAX_IMPORT_ROWS} people at a time.")
    people = []
    for n, row in enumerate(rows[1:], start=2):
        p = {field: (row[i] if i < len(row) else "") for i, field in columns.items()}
        p["row"] = n
        p["languages"] = split_list(p.get("languages", ""))
        p["available_assets"] = split_list(p.get("available_assets", ""))
        p["experience_level"] = experience(p.get("experience_level", ""))
        people.append(p)
    return people


def phone_key(phone: str | None) -> str:
    """Last 10 digits, so +91 98… and 098… count as the same number."""
    return re.sub(r"\D", "", phone or "")[-10:]


def matches_a_need(specialty: str) -> bool:
    return any(_cluster_specialty_match(c, specialty) for c in CLUSTERS)
