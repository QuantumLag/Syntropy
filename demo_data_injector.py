"""
Push the Syntropy demo dataset to Firebase Firestore (wipes reports, volunteers
and raw_files first). Requires firebase_key.json.

When no Firebase key is configured the backend seeds a local JSON store with
the same data automatically, so this script is only needed for Firestore.
"""

import sys

import firebase_admin
from firebase_admin import credentials, firestore

from app.services.demo_seed import INCIDENTS, VOLUNTEERS, apply_seed  # noqa: F401


def run():
    if "--wipe" not in sys.argv:
        print("Firestore holds your real data. This DELETES it and loads the demo set.")
        print("If you're sure: python demo_data_injector.py --wipe")
        return
    print("Initializing Firebase...")
    try:
        if not firebase_admin._apps:
            firebase_admin.initialize_app(credentials.Certificate("firebase_key.json"))
    except Exception as e:
        print(f"Error initializing firebase (make sure firebase_key.json exists): {e}")
        return
    counts = apply_seed(firestore.client(), wipe=True)
    print(f"Demo data injection complete: {counts}")


if __name__ == "__main__":
    run()
