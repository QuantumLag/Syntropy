"""
Demo dataset for Syntropy: incidents across every cluster and status, a volunteer
roster with logins, mission updates, and a vault of raw field files (the sample
PDFs/photos/audio in ./uploads plus generated field notes).

Everything uses fixed IDs so cross-references (deployed teams, linked files,
mission updates) stay consistent. Timestamps are relative to "now" so the
dashboard always looks recent.
"""

from datetime import datetime, timedelta, timezone
import os
from pathlib import Path

_ROOT = Path(__file__).resolve().parents[2]
_UPLOADS = _ROOT / "uploads"
_SEED_FILES = Path(os.getenv("DATA_DIR") or _ROOT / "data") / "seed_files"


# ---------------------------------------------------------------------------
# Volunteers — username is the lowercase first name (Dr. Sara Khan -> "sara")
# ---------------------------------------------------------------------------
VOLUNTEERS = [
    # id, name, specialty, experience, lat, lng, area, assets, missions_completed, languages
    ("vol-01", "Dr. Sara Khan", "Emergency Medicine / Health", "Medical Professional", 12.9710, 77.5900, "Central Bangalore",
     ["Basic Trauma Kit", "Access to Insulin supply"], 34, ["English", "Hindi", "Urdu"]),
    ("vol-02", "Arjun Mehta", "Logistics & Supply Chain", "Expert", 13.0350, 77.5970, "Bangalore North",
     ["4x4 Truck", "Portable Generator"], 41, ["English", "Hindi", "Kannada"]),
    ("vol-03", "Priya Das", "Protection & Safety", "Expert", 12.9600, 77.5700, "Chamrajpet",
     ["Solar Lighting Kits", "Child-friendly space kit"], 27, ["English", "Bengali", "Kannada"]),
    ("vol-04", "Rahul Verma", "WASH / Water Engineering", "Expert", 12.9250, 77.6700, "Bellandur",
     ["Water testing kit", "Chlorination tablets (5,000)"], 38, ["English", "Hindi"]),
    ("vol-05", "Ananya Singh", "Health / Nursing", "Intermediate", 12.9800, 77.5800, "Malleshwaram",
     ["First aid kit", "BP monitor"], 12, ["English", "Hindi"]),
    ("vol-06", "Vikram Patel", "Logistics", "Expert", 12.9100, 77.6200, "BTM Layout",
     ["Cargo van", "Satellite phone"], 52, ["English", "Gujarati", "Hindi"]),
    ("vol-07", "Neha Sharma", "WASH / Hygiene Promotion", "Beginner", 12.9300, 77.6600, "Sarjapur Road",
     ["Hygiene kits (200)"], 3, ["English", "Hindi"]),
    ("vol-08", "Sanjay Gupta", "Protection / Crowd Safety", "Intermediate", 12.9650, 77.5800, "Gandhinagar",
     ["Megaphone", "Barrier tape"], 15, ["English", "Hindi", "Kannada"]),
    ("vol-09", "Kavita Reddy", "Health / Community Health Worker", "Beginner", 12.9750, 77.5650, "Majestic",
     ["ORS sachets (500)"], 5, ["English", "Telugu", "Kannada"]),
    ("vol-10", "Amit Kumar", "Logistics / Driver", "Beginner", 12.9850, 77.6500, "Indiranagar",
     ["Motorbike"], 2, ["English", "Hindi"]),
    ("vol-11", "Meera Iyer", "Education / Teacher", "Expert", 13.0200, 77.6400, "Hebbal",
     ["Science kits (10)", "Tarpaulin classroom"], 22, ["English", "Tamil", "Kannada"]),
    ("vol-12", "Farhan Ali", "Shelter / Construction", "Expert", 12.9900, 77.6050, "Shivajinagar",
     ["Structural survey kit", "Shoring props"], 30, ["English", "Urdu", "Kannada"]),
    ("vol-13", "Lakshmi Nair", "Food Security / Nutrition", "Intermediate", 12.9350, 77.6100, "Koramangala",
     ["Dry ration kits (150)"], 9, ["English", "Malayalam"]),
    ("vol-14", "Rohan Joshi", "Search & Rescue / Protection", "Expert", 12.9080, 77.4850, "Kengeri",
     ["Rope rescue kit", "Inflatable boat"], 19, ["English", "Marathi", "Kannada"]),
    ("vol-15", "Divya Rao", "Health / Mental Health & Psychosocial", "Intermediate", 13.0050, 77.5550, "Rajajinagar",
     ["PFA toolkit"], 8, ["English", "Kannada"]),
    ("vol-16", "Karthik Shetty", "Education / Child Protection", "Beginner", 12.9560, 77.7000, "Marathahalli",
     ["Learning kits (60)"], 1, ["English", "Kannada", "Tulu"]),
]

# ---------------------------------------------------------------------------
# Incidents
# ---------------------------------------------------------------------------
# hours_ago, status, team (lead first), source file key
INCIDENTS = [
    {
        "id": "rep-majestic-stampede", "hours_ago": 2, "status": "pending_review",
        "category": "Emergency Medical", "un_cluster": "Health", "location": "Majestic Bus Stand",
        "latitude": 12.9766, "longitude": 77.5713, "priority_score": 9.5,
        "priority_breakdown": {"severity": 10, "urgency": 9, "vulnerability": 9},
        "raw_transcription": "Multiple casualties after a stampede near platform 3. At least 14 injured, 3 critical. Immediate trauma kits needed.",
        "priority_reasoning": "Mass casualty event with critical injuries and ongoing crowd risk; every hour of delay increases fatalities.",
        "gap_analysis": "No advanced life support ambulances on scene and a shortage of trauma doctors.",
        "field_observations": {"injured": "14", "critical": "3", "crowd_density": "Very high"},
        "context": "Reported via CCTV command center and two field volunteers.", "reported_by": "CCTV Command Center",
        "certainty": 9,
    },
    {
        "id": "rep-hebbal-borehole", "hours_ago": 5, "status": "deployed", "team": ["vol-04", "vol-07", "vol-01"],
        "category": "Water contamination", "un_cluster": "WASH", "location": "Hebbal Transit Camp",
        "latitude": 13.0358, "longitude": 77.5970, "priority_score": 9.2,
        "priority_breakdown": {"severity": 9, "urgency": 10, "vulnerability": 9},
        "raw_transcription": "Emergency report from Hebbal transit camp. The main water borehole has been contaminated by sewage overflow. 2,000 people have zero access to clean water for the last 24 hours. Outbreak of diarrhea reported among children.",
        "priority_reasoning": "2,000 people below the 3 L/day survival threshold plus an active diarrhoea outbreak among children.",
        "gap_analysis": "No safe drinking water source; emergency water trucking and chlorination are needed immediately.",
        "field_observations": {"people_affected": "2,000", "time_without_water": "24 hours", "health": "Diarrhoea outbreak in children"},
        "context": "Scanned camp-manager report (PDF).", "reported_by": "Camp Manager, Hebbal", "source": "ngo3", "certainty": 8,
    },
    {
        "id": "rep-shivajinagar-collapse", "hours_ago": 9, "status": "deployed", "team": ["vol-12", "vol-14", "vol-05"],
        "category": "Building collapse", "un_cluster": "Protection", "location": "Shivajinagar Commercial Street",
        "latitude": 12.9857, "longitude": 77.6057, "priority_score": 8.8,
        "priority_breakdown": {"severity": 9, "urgency": 9, "vulnerability": 8},
        "raw_transcription": "Photo shows a multi-storey commercial building with collapsed upper floors and debris spilling onto the street. Residents report people possibly trapped on the second floor.",
        "priority_reasoning": "Possible trapped occupants and risk of secondary collapse onto a busy street.",
        "gap_analysis": "Structural engineers and search-and-rescue equipment are needed before re-entry.",
        "field_observations": {"floors_collapsed": "2-3", "possible_trapped": "Unknown", "road": "Blocked"},
        "context": "Photo uploaded by a passer-by, verified by police control room.", "reported_by": "Field photo (citizen)",
        "source": "structural", "certainty": 7,
    },
    {
        "id": "rep-bellandur-sewer", "hours_ago": 7, "status": "pending_review",
        "category": "Infrastructure", "un_cluster": "WASH", "location": "Bellandur Lake Area",
        "latitude": 12.9279, "longitude": 77.6684, "priority_score": 8.2,
        "priority_breakdown": {"severity": 8, "urgency": 8, "vulnerability": 8},
        "raw_transcription": "Sewer line collapsed into the main water supply line. Risk of massive contamination across 4 apartment blocks.",
        "priority_reasoning": "Severe public health risk from water contamination affecting a dense residential area.",
        "gap_analysis": "Need immediate water testing kits and an alternative clean water supply.",
        "field_observations": {"risk": "Contamination", "scale": "Neighbourhood"},
        "context": "Reported by local RWAs.", "reported_by": "Bellandur RWA", "certainty": 7,
    },
    {
        "id": "rep-electronic-city-shelter", "hours_ago": 20, "status": "pending_review",
        "category": "Displacement", "un_cluster": "Health", "location": "Electronic City Shelter",
        "latitude": 12.8452, "longitude": 77.6602, "priority_score": 8.0,
        "priority_breakdown": {"severity": 8, "urgency": 8, "vulnerability": 9},
        "raw_transcription": "Displaced families are reporting a lack of medical supplies. Many elderly people are missing their insulin. Furthermore, the temporary shelter has no lighting at night, making women and children feel unsafe.",
        "priority_reasoning": "Insulin-dependent elderly without medication plus protection risks for women and children at night.",
        "gap_analysis": "Insulin and chronic-disease medicines are missing; shelter needs lighting for safety.",
        "field_observations": {"vulnerable_groups": "Elderly, women, children", "missing": "Insulin, lighting"},
        "context": "NGO partner situation report (PDF).", "reported_by": "Partner NGO", "source": "ngo5", "certainty": 7,
    },
    {
        "id": "rep-kr-market-fire", "hours_ago": 12, "status": "pending_review",
        "category": "Fire", "un_cluster": "Protection", "location": "KR Market",
        "latitude": 12.9610, "longitude": 77.5735, "priority_score": 7.5,
        "priority_breakdown": {"severity": 7, "urgency": 9, "vulnerability": 6},
        "raw_transcription": "Fire broken out in flower market sector. High density area, rapid spread.",
        "priority_reasoning": "Dense urban fire with property and potential life risk.",
        "gap_analysis": "Fire trucks struggling to enter due to narrow lanes; crowd control needed.",
        "field_observations": {"spread": "Rapid", "area": "Commercial"},
        "context": "Multiple calls to emergency hotline.", "reported_by": "Emergency hotline", "certainty": 8,
    },
    {
        "id": "rep-north-blr-water", "hours_ago": 50, "status": "pending_review",
        "category": "Water scarcity", "un_cluster": "WASH", "location": "North Bangalore (Yelahanka)",
        "latitude": 13.1007, "longitude": 77.5963, "priority_score": 6.4,
        "priority_breakdown": {"severity": 6, "urgency": 7, "vulnerability": 6},
        "raw_transcription": "Location: Bangalore. Reason: Water scarcity. Families affected: entire north Bangalore. Time elapsed: few days.",
        "priority_reasoning": "Widespread but not yet acute; supply is intermittent rather than absent.",
        "gap_analysis": "Tanker schedule and 15 L/person/day supply not being met in several wards.",
        "field_observations": {"families_affected": "Entire north Bangalore", "time_elapsed": "Few days"},
        "context": "Ward volunteer form (PDF).", "reported_by": "Ward volunteer", "source": "ngo", "certainty": 5,
    },
    {
        "id": "rep-koramangala-ration", "hours_ago": 96, "status": "pending_review",
        "category": "Food shortage", "un_cluster": "Food Security", "location": "Ejipura Slum, Koramangala",
        "latitude": 12.9405, "longitude": 77.6260, "priority_score": 6.1,
        "priority_breakdown": {"severity": 6, "urgency": 6, "vulnerability": 7},
        "raw_transcription": "Daily-wage families in Ejipura have had no work for 10 days after the flood. 85 households report skipping meals; ration shop stock is exhausted.",
        "priority_reasoning": "Food insecurity among daily-wage households is escalating but not yet at famine levels.",
        "gap_analysis": "Dry ration distribution for 85 households for 2 weeks.",
        "field_observations": {"households": "85", "days_without_work": "10"},
        "context": "Community kitchen volunteer report.", "reported_by": "Community kitchen", "certainty": 6,
    },
    {
        "id": "rep-whitefield-shelter", "hours_ago": 110, "status": "resolved", "team": ["vol-12", "vol-02", "vol-13"],
        "category": "Shelter damage", "un_cluster": "Shelter", "location": "Whitefield Labour Camp",
        "latitude": 12.9698, "longitude": 77.7500, "priority_score": 5.6,
        "priority_breakdown": {"severity": 5, "urgency": 6, "vulnerability": 6},
        "raw_transcription": "Strong winds tore off tin roofs from 30 temporary shelters at the labour camp. Families sleeping in the open.",
        "priority_reasoning": "Exposure risk for 30 families; resolved after tarpaulin distribution.",
        "gap_analysis": "Tarpaulins and roofing repair for 30 shelters.",
        "field_observations": {"shelters_damaged": "30"},
        "context": "Site supervisor call.", "reported_by": "Site supervisor", "certainty": 8,
    },
    {
        "id": "rep-indiranagar-power", "hours_ago": 130, "status": "resolved", "team": ["vol-06", "vol-10"],
        "category": "Utility Failure", "un_cluster": "Logistics", "location": "Indiranagar 100ft Road",
        "latitude": 12.9784, "longitude": 77.6408, "priority_score": 4.5,
        "priority_breakdown": {"severity": 4, "urgency": 5, "vulnerability": 4},
        "raw_transcription": "Transformer blew up. Power out for 4 blocks including a dialysis centre on backup power.",
        "priority_reasoning": "Utility disruption with one critical facility on backup power.",
        "gap_analysis": "Generator fuel for the dialysis centre until BESCOM restores power.",
        "field_observations": {"impact": "Power outage", "critical_facility": "Dialysis centre"},
        "context": "Reported by area residents.", "reported_by": "Residents", "certainty": 8,
    },
    {
        "id": "rep-silkboard-truck", "hours_ago": 150, "status": "resolved", "team": ["vol-06"],
        "category": "Transport", "un_cluster": "Logistics", "location": "Silk Board Junction",
        "latitude": 12.9176, "longitude": 77.6235, "priority_score": 3.0,
        "priority_breakdown": {"severity": 2, "urgency": 4, "vulnerability": 2},
        "raw_transcription": "Truck breakdown blocking 2 lanes. Severe traffic jam extending for miles.",
        "priority_reasoning": "Standard traffic incident, no injuries.",
        "gap_analysis": "Heavy recovery crane.",
        "field_observations": {"traffic": "Gridlock"},
        "context": "Traffic police notification.", "reported_by": "Traffic police", "certainty": 9,
    },
    {
        "id": "rep-yeshwanthpur-dengue", "hours_ago": 36, "status": "pending_review",
        "category": "Disease outbreak", "un_cluster": "Health", "location": "Yeshwanthpur Ward 37",
        "latitude": 13.0280, "longitude": 77.5400, "priority_score": 7.8,
        "priority_breakdown": {"severity": 8, "urgency": 8, "vulnerability": 7},
        "raw_transcription": "22 suspected dengue cases in one week in Ward 37, two children hospitalised. Stagnant water at a construction site next to the school.",
        "priority_reasoning": "Cluster of vector-borne disease near a school with hospitalised children.",
        "gap_analysis": "Fogging, larval source reduction and a community health worker for case finding.",
        "field_observations": {"suspected_cases": "22", "hospitalised": "2"},
        "context": "Primary health centre alert.", "reported_by": "PHC Yeshwanthpur", "certainty": 8,
    },
    {
        "id": "rep-hebbal-school-learning", "hours_ago": 150, "status": "pending_review",
        "category": "Education disruption", "un_cluster": "Education", "location": "Hebbal Transit Camp School Tent",
        "latitude": 13.0390, "longitude": 77.5920, "priority_score": 3.8,
        "priority_breakdown": {"severity": 3, "urgency": 3, "vulnerability": 6},
        "raw_transcription": "Camp school tent has 70 children and no learning materials. Classes held 2 hours a day.",
        "priority_reasoning": "Long-term developmental need; not a 24h crisis.",
        "gap_analysis": "Learning kits and a second volunteer teacher.",
        "field_observations": {"children": "70"},
        "context": "Camp education focal point.", "reported_by": "Camp education focal point", "certainty": 7,
    },
    # Everyday community needs with real Bengaluru photos; the details are made up (uploads/sample_photos/CREDITS.md)
    {
        "id": "rep-garbage", "hours_ago": 26, "status": "pending_review",
        "category": "Waste collection", "un_cluster": "WASH", "location": "Vishwapriya Nagar, Begur",
        "latitude": 12.884, "longitude": 77.627, "priority_score": 6.3,
        "priority_breakdown": {"severity": 6, "urgency": 7, "vulnerability": 6},
        "raw_transcription": "Household waste is piled along about 50 metres of road beside a drain. Residents say it hasn't been collected for two weeks.",
        "priority_reasoning": "Open waste beside a drain attracts pests and can block storm water before the next rain.",
        "gap_analysis": "A one-off clean-up, then regular collection and segregation bins.",
        "field_observations": {},
        "context": "Photo report.", "reported_by": "Residents' group", "source": "photo-garbage", "certainty": 7,
    },
    {
        "id": "rep-drain", "hours_ago": 44, "status": "pending_review",
        "category": "Sewage in drain", "un_cluster": "WASH", "location": "Bellandur Lake East",
        "latitude": 12.934, "longitude": 77.683, "priority_score": 7.1,
        "priority_breakdown": {"severity": 7, "urgency": 7, "vulnerability": 7},
        "raw_transcription": "Frothy, foul-smelling water is flowing down the storm drain into the lake. People living alongside it report skin irritation.",
        "priority_reasoning": "Continuing exposure to polluted water next to homes.",
        "gap_analysis": "Water testing and a hygiene awareness session for nearby homes.",
        "field_observations": {},
        "context": "Photo report.", "reported_by": "Lake volunteers", "source": "photo-drain", "certainty": 7,
    },
    {
        "id": "rep-lake", "hours_ago": 120, "status": "pending_review",
        "category": "Lake clean-up", "un_cluster": "WASH", "location": "Bellandur Lake",
        "latitude": 12.9355, "longitude": 77.667, "priority_score": 4.2,
        "priority_breakdown": {"severity": 4, "urgency": 3, "vulnerability": 5},
        "raw_transcription": "Weeds now cover most of the lake surface. A volunteer group wants help with a weekend clean-up and planting drive.",
        "priority_reasoning": "Long-term environmental need with no immediate danger.",
        "gap_analysis": "40 volunteers, gloves and waste bags for one weekend.",
        "field_observations": {},
        "context": "Photo report.", "reported_by": "Lake volunteers", "source": "photo-lake", "certainty": 7,
    },
    {
        "id": "rep-homes", "hours_ago": 16, "status": "pending_review",
        "category": "Unsafe housing", "un_cluster": "Shelter", "location": "Munnekollala, Marathahalli",
        "latitude": 12.9515, "longitude": 77.711, "priority_score": 7.4,
        "priority_breakdown": {"severity": 7, "urgency": 7, "vulnerability": 9},
        "raw_transcription": "Construction workers' families are living under plastic sheets. Several roofs leak and there is no drainage between the homes.",
        "priority_reasoning": "Families with young children have little protection from rain.",
        "gap_analysis": "Tarpaulins, ropes and raised flooring for about 35 homes.",
        "field_observations": {},
        "context": "Photo report.", "reported_by": "Community worker", "source": "photo-homes", "certainty": 7,
    },
    {
        "id": "rep-school-roof", "hours_ago": 60, "status": "pending_review",
        "category": "School repairs", "un_cluster": "Education", "location": "Government School, Ashoknagar",
        "latitude": 12.97, "longitude": 77.608, "priority_score": 5.4,
        "priority_breakdown": {"severity": 5, "urgency": 4, "vulnerability": 7},
        "raw_transcription": "Roof tiles are missing and broken above the veranda. Teachers want it checked before children use it in the rain.",
        "priority_reasoning": "Learning can be disrupted and loose tiles are a hazard, but nobody has been hurt.",
        "gap_analysis": "A roof inspection, replacement tiles and two skilled volunteers.",
        "field_observations": {},
        "context": "Photo report.", "reported_by": "School teacher", "source": "photo-school-roof", "certainty": 7,
    },
    {
        "id": "rep-tutors", "hours_ago": 90, "status": "pending_review",
        "category": "Volunteer tutors", "un_cluster": "Education", "location": "Government School, Munnekollala",
        "latitude": 12.953, "longitude": 77.709, "priority_score": 4.0,
        "priority_breakdown": {"severity": 3, "urgency": 3, "vulnerability": 6},
        "raw_transcription": "The school would like volunteers for after-class reading and maths, three evenings a week, for 45 children.",
        "priority_reasoning": "A learning-support need rather than an emergency.",
        "gap_analysis": "Four volunteer tutors and basic reading material.",
        "field_observations": {},
        "context": "Photo report.", "reported_by": "School teacher", "source": "photo-tutors", "certainty": 7,
    },
    {
        "id": "rep-health", "hours_ago": 34, "status": "pending_review",
        "category": "Health check-up camp", "un_cluster": "Health", "location": "Primary Health Centre, Agara",
        "latitude": 12.923, "longitude": 77.643, "priority_score": 5.8,
        "priority_breakdown": {"severity": 5, "urgency": 6, "vulnerability": 7},
        "raw_transcription": "The centre is planning a free weekend check-up for older residents and needs help with registration and blood pressure checks.",
        "priority_reasoning": "Older people nearby are missing regular check-ups.",
        "gap_analysis": "Two nurses, four helpers and three blood pressure monitors.",
        "field_observations": {},
        "context": "Photo report.", "reported_by": "Health worker", "source": "photo-health", "certainty": 7,
    },
    {
        "id": "rep-pothole", "hours_ago": 52, "status": "pending_review",
        "category": "Road repair", "un_cluster": "Logistics", "location": "Outer Ring Road, Marathahalli",
        "latitude": 12.9569, "longitude": 77.7011, "priority_score": 3.9,
        "priority_breakdown": {"severity": 4, "urgency": 4, "vulnerability": 4},
        "raw_transcription": "A pothole filled with loose gravel is making two-wheelers skid near the kerb.",
        "priority_reasoning": "Risk of minor accidents on a busy road.",
        "gap_analysis": "Warning cones now, and a proper repair request to the city.",
        "field_observations": {},
        "context": "Photo report.", "reported_by": "Commuter", "source": "photo-pothole", "certainty": 7,
    },
    {
        "id": "rep-digging", "hours_ago": 21, "status": "pending_review",
        "category": "Unsafe road work", "un_cluster": "Logistics", "location": "Munnekollala Main Road",
        "latitude": 12.95, "longitude": 77.713, "priority_score": 5.1,
        "priority_breakdown": {"severity": 5, "urgency": 6, "vulnerability": 5},
        "raw_transcription": "A cable trench has been left open in the road with no barricade or light. Two-wheelers are passing right next to it.",
        "priority_reasoning": "An open trench is a serious fall risk after dark.",
        "gap_analysis": "Barricades, reflective tape and someone to follow up with the contractor.",
        "field_observations": {},
        "context": "Photo report.", "reported_by": "Resident", "source": "photo-digging", "certainty": 7,
    },
]

# Mission updates for deployed/resolved incidents: (report, volunteer, status, note, hours_ago)
MISSION_UPDATES = [
    ("rep-hebbal-borehole", "vol-04", "en_route", "Leaving Bellandur with chlorination tablets and test kit.", 4.5),
    ("rep-hebbal-borehole", "vol-04", "on_site", "Borehole sealed off. Setting up chlorinated tank, 5,000 L.", 3.5),
    ("rep-hebbal-borehole", "vol-01", "on_site", "ORS corner set up at camp clinic; 31 children treated so far.", 2.0),
    ("rep-hebbal-borehole", "vol-07", "en_route", "Bringing 200 hygiene kits.", 1.5),
    ("rep-shivajinagar-collapse", "vol-12", "on_site", "Cordon in place. East wall unstable, no re-entry until shored.", 8.0),
    ("rep-shivajinagar-collapse", "vol-14", "on_site", "Voice contact with 2 people on floor 2. Starting extraction.", 6.5),
    ("rep-shivajinagar-collapse", "vol-05", "en_route", None, 6.0),
    ("rep-whitefield-shelter", "vol-12", "completed", "All 30 roofs secured with tarpaulin and ropes.", 98.0),
    ("rep-whitefield-shelter", "vol-02", "completed", "Delivered 60 tarpaulins.", 100.0),
    ("rep-whitefield-shelter", "vol-13", "completed", "Hot meals for 2 days arranged with community kitchen.", 99.0),
    ("rep-indiranagar-power", "vol-06", "completed", "Generator fuel delivered to dialysis centre.", 125.0),
    ("rep-indiranagar-power", "vol-10", "completed", None, 124.0),
    ("rep-silkboard-truck", "vol-06", "completed", "Crane arrived, lanes cleared.", 147.0),
    ("rep-yeshwanthpur-dengue", "vol-15", "offered", "I live 2 km away and can help with house-to-house case finding.", 30.0),
]

# Vault files: key -> (file name on disk / generated, fileType, hours_ago, uploaded_by, linked report)
_UPLOAD_FILES = {
    "ngo3": ("ngo3.pdf", "pdf", 5.2, "Camp Manager, Hebbal", "rep-hebbal-borehole"),
    "structural": ("structural damage.jpg", "image", 9.1, "Citizen upload", "rep-shivajinagar-collapse"),
    "ngo5": ("ngo5.pdf", "pdf", 20.3, "Partner NGO", "rep-electronic-city-shelter"),
    "ngo": ("ngo.pdf", "pdf", 50.1, "Ward volunteer", "rep-north-blr-water"),
    "audio": ("NG0audio.mp3", "audio", 0.6, "Field worker voice note", None),   # voice report, not yet processed
    "photo-garbage": ("sample_photos/roadside_garbage_vishwapriya_nagar.jpg", "image", 26.1, "Residents' group", "rep-garbage"),
    "photo-drain": ("sample_photos/polluted_drain_bellandur.jpg", "image", 44.1, "Lake volunteers", "rep-drain"),
    "photo-lake": ("sample_photos/weed_covered_lake_bellandur.jpg", "image", 120.1, "Lake volunteers", "rep-lake"),
    "photo-homes": ("sample_photos/tarpaulin_homes_munnekollala.jpg", "image", 16.1, "Community worker", "rep-homes"),
    "photo-school-roof": ("sample_photos/school_roof_ashoknagar.jpg", "image", 60.1, "School teacher", "rep-school-roof"),
    "photo-tutors": ("sample_photos/government_school_munnekollala.jpg", "image", 90.1, "School teacher", "rep-tutors"),
    "photo-health": ("sample_photos/health_centre_agara.jpg", "image", 34.1, "Health worker", "rep-health"),
    "photo-pothole": ("sample_photos/pothole_bengaluru_road.jpg", "image", 52.1, "Commuter", "rep-pothole"),
    "photo-digging": ("sample_photos/road_digging_munnekollala.jpg", "image", 21.1, "Resident", "rep-digging"),
}

_GENERATED_NOTES = {
    "note-kr-market": ("kr_market_hotline_log.txt", 12.1, "Emergency hotline", "rep-kr-market-fire",
                       "HOTLINE LOG 18:42\nCaller: shop owner, KR Market flower section\nFire spreading along stalls 40-60.\nNarrow lanes, fire tender stuck at Avenue Road.\nRequest crowd control volunteers.\n"),
    "note-dengue": ("phc_dengue_alert_ward37.txt", 36.2, "PHC Yeshwanthpur", "rep-yeshwanthpur-dengue",
                    "PHC ALERT\nWard 37 - 22 suspected dengue cases this week (NS1+ 9).\n2 children admitted to Indira Gandhi Institute of Child Health.\nBreeding site: construction pit next to Govt. school.\n"),
    "note-ration": ("ejipura_household_survey.csv", 96.3, "Community kitchen", "rep-koramangala-ration",
                    "household_id,members,meals_per_day,income_days_last_2wks\nEJ-001,5,1,0\nEJ-002,3,2,1\nEJ-003,6,1,0\nEJ-004,4,1,2\nEJ-005,7,1,0\n"),
    "note-majestic": ("majestic_cctv_incident_report.txt", 2.1, "CCTV Command Center", "rep-majestic-stampede",
                      "CCTV INCIDENT 07:55\nCrowd surge at platform 3 stairway after bus announcement.\n14 injured, 3 unconscious.\nBMTC staff requesting ambulances and trauma kits.\n"),
}


def _username(name: str) -> str:
    return name.replace("Dr. ", "").split()[0].lower()


def build_seed(now: datetime | None = None) -> dict[str, dict[str, dict]]:
    """Return {collection: {doc_id: doc}} for the whole demo dataset."""
    now = now or datetime.now(timezone.utc)
    iso = lambda hours: (now - timedelta(hours=hours)).isoformat()
    vol_by_id = {v[0]: v for v in VOLUNTEERS}

    # Active missions per volunteer = deployed (not resolved) incidents they're on.
    active: dict[str, int] = {}
    for inc in INCIDENTS:
        if inc["status"] == "deployed":
            for vid in inc.get("team", []):
                active[vid] = active.get(vid, 0) + 1

    volunteers = {}
    for vid, name, specialty, exp, lat, lng, area, assets, done, langs in VOLUNTEERS:
        volunteers[vid] = {
            "name": name, "username": _username(name), "specialty": specialty, "experience_level": exp,
            "latitude": lat, "longitude": lng, "location": area, "available_assets": assets,
            "missions_completed": done, "languages": langs,
            "active_missions": active.get(vid, 0),
            "status": "available",
            "phone": f"+91 98{int(vid[-2:]):02d} 55 01{int(vid[-2:]):02d}",
            "joined": (now - timedelta(days=30 * (int(vid[-2:]) % 11 + 2))).date().isoformat(),
        }
    volunteers["vol-09"]["status"] = "off_duty"  # one volunteer off duty, for the availability filter

    raw_files = {}
    file_for_report = {}
    for key, (fname, ftype, hours, by, report_id) in _UPLOAD_FILES.items():
        path = _UPLOADS / fname
        if not path.exists():
            continue
        fid = f"file-{key}"
        raw_files[fid] = {
            "id": fid, "fileName": path.name, "fileType": ftype, "size": path.stat().st_size,
            "uploadedBy": by, "timestamp": iso(hours), "isProcessed": report_id is not None,
            "linkedReportId": report_id, "url": f"/files/{fid}/download", "localPath": str(path),
        }
        if report_id:
            file_for_report[report_id] = (fid, path.name)

    _SEED_FILES.mkdir(parents=True, exist_ok=True)
    for fid, (fname, hours, by, report_id, text) in _GENERATED_NOTES.items():
        path = _SEED_FILES / fname
        path.write_text(text, encoding="utf-8")
        raw_files[fid] = {
            "id": fid, "fileName": fname, "fileType": "form", "size": path.stat().st_size,
            "uploadedBy": by, "timestamp": iso(hours), "isProcessed": True,
            "linkedReportId": report_id, "url": f"/files/{fid}/download", "localPath": str(path),
        }
        file_for_report.setdefault(report_id, (fid, fname))

    updates_by_report: dict[str, list] = {}
    for rid, vid, status, note, hours in MISSION_UPDATES:
        updates_by_report.setdefault(rid, []).append({
            "volunteer_id": vid, "volunteer_name": vol_by_id[vid][1], "status": status,
            "note": note, "at": iso(hours),
        })

    reports = {}
    for inc in INCIDENTS:
        doc = {k: v for k, v in inc.items() if k not in ("id", "hours_ago", "team", "source")}
        rid = inc["id"]
        doc.update({
            "created_at": iso(inc["hours_ago"]), "briefing": None, "ai_mode": "demo-seed",
            "mission_updates": sorted(updates_by_report.get(rid, []), key=lambda u: u["at"]),
        })
        if rid in file_for_report:
            doc["source_file_id"], doc["source_file"] = file_for_report[rid]
        team = inc.get("team")
        if team:
            doc["deployed_team"] = team
            doc["deployed_roles"] = {vid: ("Lead" if i == 0 else "Support") for i, vid in enumerate(team)}
            doc["deployed_at"] = iso(inc["hours_ago"] - 0.5)
        reports[rid] = doc

    return {"reports": reports, "volunteers": volunteers, "raw_files": raw_files}


def apply_seed(db, wipe: bool = False) -> dict[str, int]:
    """Write the demo dataset into a Firestore-like client."""
    data = build_seed()
    if wipe:
        for col in ("activity", "settings"):
            for doc in list(db.collection(col).stream()):
                doc.reference.delete()
    for col in ("reports", "volunteers", "raw_files"):
        if wipe:
            for doc in list(db.collection(col).stream()):
                doc.reference.delete()
        for doc_id, doc in data[col].items():
            db.collection(col).document(doc_id).set(doc)
    return {col: len(docs) for col, docs in data.items()}
