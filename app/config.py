import os
from dotenv import load_dotenv

load_dotenv()

GEMINI_API_KEY = (os.getenv("GEMINI_API_KEY") or "").strip().strip('"').strip("'") or None
MODEL_NAME = os.getenv("GEMINI_MODEL", "gemini-2.5-flash-lite")
NGO_MISSION = os.getenv("NGO_MISSION", "General")
