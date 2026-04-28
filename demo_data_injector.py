import os
import random
import time
import firebase_admin
from firebase_admin import credentials, firestore

# Realistic incidents in Bangalore
INCIDENTS = [
    {
        "category": "Emergency Medical",
        "un_cluster": "Health",
        "priority_score": 9.5,
        "location": "Majestic Bus Stand",
        "status": "pending_review",
        "raw_transcription": "Multiple casualties after a stampede near platform 3. Immediate trauma kits needed.",
        "priority_reasoning": "High priority: mass casualty event requiring immediate emergency medical support.",
        "gap_analysis": "No advanced life support ambulances on scene. Shortage of trauma doctors.",
        "priority_breakdown": {"severity": 9.8, "urgency": 9.5, "vulnerability": 9.0},
        "field_observations": {"casualties": "High", "severity": "Critical"},
        "context": "Reported via CCTV command center.",
        "latitude": 12.9766,
        "longitude": 77.5713,
    },
    {
        "category": "Infrastructure",
        "un_cluster": "WASH",
        "priority_score": 8.2,
        "location": "Bellandur Lake Area",
        "status": "pending_review",
        "raw_transcription": "Sewer line collapsed into the main water supply line. Risk of massive contamination.",
        "priority_reasoning": "High priority: severe public health risk due to water contamination.",
        "gap_analysis": "Need immediate water testing kits and alternative clean water supply.",
        "priority_breakdown": {"severity": 8.5, "urgency": 8.0, "vulnerability": 8.0},
        "field_observations": {"risk": "Contamination", "scale": "Neighborhood"},
        "context": "Reported by local RWAs.",
        "latitude": 12.9279,
        "longitude": 77.6684,
    },
    {
        "category": "Fire",
        "un_cluster": "Protection",
        "priority_score": 7.5,
        "location": "KR Market",
        "status": "pending_review",
        "raw_transcription": "Fire broken out in flower market sector. High density area, rapid spread.",
        "priority_reasoning": "Moderate-High priority: dense urban fire with property and potential life risk.",
        "gap_analysis": "Fire trucks struggling to enter due to narrow lanes. Need crowd control.",
        "priority_breakdown": {"severity": 7.0, "urgency": 8.5, "vulnerability": 6.5},
        "field_observations": {"spread": "Rapid", "area": "Commercial"},
        "context": "Multiple calls to emergency hotline.",
        "latitude": 12.9610,
        "longitude": 77.5735,
    },
    {
        "category": "Utility Failure",
        "un_cluster": "Logistics",
        "priority_score": 4.5,
        "location": "Indiranagar 100ft Road",
        "status": "pending_review",
        "raw_transcription": "Transformer blew up. Power out for 4 blocks.",
        "priority_reasoning": "Moderate priority: utility disruption but no immediate life threat.",
        "gap_analysis": "Need BESCOM coordination to restore power.",
        "priority_breakdown": {"severity": 3.5, "urgency": 5.5, "vulnerability": 4.5},
        "field_observations": {"impact": "Power Outage"},
        "context": "Reported by area residents.",
        "latitude": 12.9784,
        "longitude": 77.6408,
    },
    {
        "category": "Transport",
        "un_cluster": "Logistics",
        "priority_score": 3.0,
        "location": "Silk Board Junction",
        "status": "pending_review",
        "raw_transcription": "Truck breakdown blocking 2 lanes. Severe traffic jam extending for miles.",
        "priority_reasoning": "Low priority: standard traffic incident, no injuries.",
        "gap_analysis": "Need heavy recovery crane.",
        "priority_breakdown": {"severity": 2.5, "urgency": 4.0, "vulnerability": 2.0},
        "field_observations": {"traffic": "Gridlock"},
        "context": "Traffic police notification.",
        "latitude": 12.9176,
        "longitude": 77.6235,
    }
]

VOLUNTEERS = [
    {"name": "Dr. Sara Khan", "specialty": "Health", "experience_level": "Expert", "active_missions": 0, "latitude": 12.9710, "longitude": 77.5900},
    {"name": "Arjun Mehta", "specialty": "Logistics", "experience_level": "Intermediate", "active_missions": 1, "latitude": 12.9300, "longitude": 77.6500},
    {"name": "Priya Das", "specialty": "Protection", "experience_level": "Expert", "active_missions": 0, "latitude": 12.9600, "longitude": 77.5700},
    {"name": "Rahul Verma", "specialty": "WASH", "experience_level": "Expert", "active_missions": 0, "latitude": 12.9250, "longitude": 77.6700},
    {"name": "Ananya Singh", "specialty": "Health", "experience_level": "Intermediate", "active_missions": 0, "latitude": 12.9800, "longitude": 77.5800},
    {"name": "Vikram Patel", "specialty": "Logistics", "experience_level": "Expert", "active_missions": 3, "latitude": 12.9100, "longitude": 77.6200}, # Overloaded
    {"name": "Neha Sharma", "specialty": "WASH", "experience_level": "Beginner", "active_missions": 0, "latitude": 12.9300, "longitude": 77.6600},
    {"name": "Sanjay Gupta", "specialty": "Protection", "experience_level": "Intermediate", "active_missions": 1, "latitude": 12.9650, "longitude": 77.5800},
    {"name": "Kavita Reddy", "specialty": "Health", "experience_level": "Beginner", "active_missions": 0, "latitude": 12.9750, "longitude": 77.5650},
    {"name": "Amit Kumar", "specialty": "Logistics", "experience_level": "Beginner", "active_missions": 0, "latitude": 12.9850, "longitude": 77.6500},
]

def run():
    print("Initializing Firebase...")
    try:
        cred = credentials.Certificate("firebase_key.json")
        if not firebase_admin._apps:
            firebase_admin.initialize_app(cred)
    except Exception as e:
        print(f"Error initializing firebase (make sure firebase_key.json exists): {e}")
        return

    db = firestore.client()

    print("Wiping existing reports...")
    for doc in db.collection("reports").stream():
        doc.reference.delete()

    print("Wiping existing volunteers...")
    for doc in db.collection("volunteers").stream():
        doc.reference.delete()

    print("Injecting new realistic incidents...")
    for inc in INCIDENTS:
        # random document ID
        db.collection("reports").add(inc)

    print("Injecting diverse volunteers...")
    for vol in VOLUNTEERS:
        db.collection("volunteers").add(vol)

    print("Demo data injection complete!")

if __name__ == "__main__":
    run()
