# 🧠 AI-Powered NGO Decision Intelligence Platform

## 🚀 Overview

This project is an AI-powered, multi-modal decision intelligence platform designed to help NGOs convert raw, unstructured field data into actionable insights and strategic decisions in real time.

NGOs often collect critical information through handwritten notes, audio reports, and documents. However, this data is scattered, unstructured, and difficult to analyze quickly during emergencies.

This system bridges that gap by transforming raw inputs into structured data, prioritizing crises, and recommending actions.

---

## ❗ Problem Statement

NGOs and social organizations collect large volumes of field data, but:

* Data is often unstructured (images, audio, PDFs)
* Information is fragmented across sources
* No clear prioritization of urgent cases
* Decision-making is slow and inefficient

---

## 💡 Solution

A unified platform that:

* Accepts data in multiple formats
* Uses AI to extract and analyze information
* Generates structured insights
* Stores and organizes reports
* Enables faster, data-driven decision-making

---

## 🔥 Key Features

### 📥 Multi-Modal Input

Supports:

* Images (handwritten notes)
* Audio (voice reports)
* PDFs/documents
* Plain text

---

### 🧠 AI Processing Engine

* Extracts key metrics:

  * Location
  * Severity
  * People Affected
  * Time Elapsed
* Performs contextual analysis
* Generates strategic recommendations

---

### ✅ Structured Output Validation

* Enforced using Pydantic models
* Ensures consistent and reliable JSON responses

---

### ⚙️ Backend API

* Built using FastAPI
* Endpoint:

  * `POST /process` → Upload file and get analyzed output

---

### 🗄️ Cloud Database Integration

* Firebase Firestore used for storage
* Stores all processed reports
* Enables future analytics and tracking

---

### 🔁 Error Handling & Reliability

* Handles API failures
* Retry logic for AI responses
* Validation for incorrect outputs

---

## 🧱 System Architecture

```
User Upload (Image/Audio/PDF/Text)
            ↓
        FastAPI Backend
            ↓
    Input Processing Layer
            ↓
        AI (Gemini)
            ↓
    Pydantic Validation
            ↓
   Firebase Firestore (Storage)
            ↓
        JSON Response
```

---

## 🛠️ Tech Stack

### Backend

* Python
* FastAPI

### AI

* Gemini API

### Validation

* Pydantic

### Database

* Firebase Firestore

### Input Processing

* PIL (images)
* SpeechRecognition (audio)
* pdfplumber (PDFs)

---

## 📂 Project Structure

```
ngo-ai-platform/
│
├── app/
│   ├── main.py
│   ├── config.py
│   │
│   ├── routes/
│   │   └── process.py
│   │
│   ├── services/
│   │   ├── extractor.py
│   │   ├── ai_service.py
│   │   ├── validator.py
│   │   └── firebase_service.py
│   │
│   ├── models/
│   │   └── schema.py
│   │
│   └── utils/
│       └── helpers.py
│
├── uploads/
├── firebase_key.json
├── requirements.txt
└── README.md
```

---

## ⚙️ Setup & Running

**Prerequisites:** Python 3.11+ and the Flutter SDK (for the web dashboard).

### Quick start (Windows)

```powershell
.\start.ps1             # first run sets everything up, then starts the server
.\start.ps1 -Build      # rebuild the web app first
.\start.ps1 -BuildApk   # rebuild the Android app first
.\start.ps1 -Public     # also reachable from anywhere over HTTPS (needs cloudflared)
```

One address serves everything: http://localhost:8000. Your account decides what you see.
Demo accounts: `coordinator` / `syntropy2024`, volunteers `rahul`, `sara`, `meera`… / `field2024`.

### Volunteers on phones

1. Start the server on a computer on the same Wi-Fi. If phones can't connect, allow port 8000
   through Windows Firewall; `start.ps1` prints the command.
2. In the dashboard open **Settings** and scan the QR code with the phone. It opens `/get`.
3. **Android:** install the app from that page. **iPhone:** use the page in Safari.

| | Works offline once open | Opens with no connection |
|---|---|---|
| Android app | Yes | Yes |
| Browser over HTTPS (`-Public` or a hosted server) | Yes | Yes |
| Browser over plain `http://` on Wi-Fi | Yes | No, browsers require HTTPS for this |

### Working without signal

- Missions, briefs, team phone numbers and nearby incidents are saved on the phone at every refresh.
- Reports (text, photo or file, with GPS) and mission updates are written to the phone first, then sent
  oldest first when the server is reachable. They survive closing the app or restarting the phone.
- Every item has an id the server remembers, so a retry is never counted twice, and it keeps the time it
  happened in the field.
- With no signal for days: **Profile → Waiting to send → Save as file**, carry the file by USB or
  Bluetooth, and a coordinator uses **Files → Import from volunteer**.
- Sending happens while the app is open. Android does not send in the background yet.

### Manual start

```bash
python -m venv .venv
.venv/Scripts/pip install -r requirements.txt          # (Linux/macOS: .venv/bin/pip)
.venv/Scripts/python -m uvicorn app.main:app --port 8000

cd ngo_dashboard
flutter pub get
flutter build web                                      # served by the backend at http://localhost:8000
# or: flutter run -d chrome --dart-define=API_BASE=http://localhost:8000
```

> **Windows note:** if your Flutter SDK path contains a space (e.g. `C:\Users\First Last\flutter`),
> `flutter build web` fails in a native-asset build hook. Run Flutter via the 8.3 short path
> (`C:\Users\FIRSTL~1\flutter\bin\flutter.bat`) — `start.ps1` does this automatically.

### Configuration (`.env`, see `.env.example`)

| Variable | Purpose |
|---|---|
| `GEMINI_API_KEY` | Google AI Studio key. Without a working key the app runs in **offline mode** (keyword-based scoring; images/audio can't be transcribed). |
| `GEMINI_MODEL` | Defaults to `gemini-2.5-flash-lite`. |
| `NGO_MISSION` | `Emergency` boosts WASH/Health priority ×1.2. |
| `COORDINATOR_PASSWORD`, `VOLUNTEER_PASSWORD` | Replace the public demo passwords. Required for `-Public`. All volunteers share one password for now. |
| `PUBLIC_URL` | Address phones use when the server is hosted publicly. |
| `FIREBASE_KEY_PATH` | Service-account JSON (default `firebase_key.json`). **Optional** — without it data is stored in `data/local_db.json`, seeded with demo incidents and volunteers. Delete that file to reset. |
| `FIREBASE_STORAGE_BUCKET` | Optional; also copy raw uploads to Firebase Storage. |

The dashboard's **Settings** tab shows which datastore and AI mode are active.

### API overview

All data endpoints need `Authorization: Bearer <token>` from `/auth/login`.

| Method | Path | Description |
|---|---|---|
| POST | `/auth/login` | `{"username", "password"}` → role and a 30-day token |
| POST | `/process` | Upload a field file (image / audio / pdf / txt) + optional `location`, `reported_by`, `notes`, `client_id`, `captured_at`, `latitude`, `longitude` → AI-scored report |
| GET | `/reports` | All reports, highest priority first |
| GET | `/reports/{id}/briefing` | Volunteer matching (1 lead + 2 support) + AI strategic briefing (cached; `?refresh=true`) |
| POST | `/reports/{id}/deploy` | Deploy a team (`{"volunteer_ids": [...]}`) |
| POST | `/reports/{id}/status` | `pending_review` / `deployed` / `resolved` |
| POST | `/reports/{id}/updates` | Volunteer progress and notes; safe to retry with the same `client_id` |
| POST | `/sync/bundle` | Import a file of unsent work from a volunteer's phone |
| GET | `/volunteers` | Volunteer registry |
| GET | `/files/search?query=` · `/files/{id}/download` | Raw-file vault |
| GET | `/health` | Datastore + AI status |

---

## 📌 Current Capabilities

* Multi-format data ingestion
* AI-powered data extraction
* Structured analysis
* Strategic recommendations
* Cloud storage of reports

---

## 🚧 Future Enhancements

### 🔥 1. Priority Scoring Engine

* Assign numerical scores to reports
* Enable ranking of critical cases

---

### 📊 2. Multi-Report Analysis Dashboard

* View all reports in one place
* Identify top priority regions
* Filter and sort data

---

### 📍 3. Map-Based Visualization

* Display reports on a map
* Color-coded priority levels

---

### 🧑‍🤝‍🧑 4. Volunteer Allocation System

* Match resources to needs
* Suggest optimal deployment

---

### ⚡ 5. Real-Time Updates

* Live syncing using Firebase
* Instant updates on new reports

---

### 🧠 6. Decision Intelligence Layer

* Automated insights:

  * “Top critical area”
  * “Recommended action”
  * “Estimated impact”

---

### 🔮 7. Predictive Analytics (Advanced)

* Detect emerging crisis patterns
* Forecast resource requirements

---

## 🎯 Vision

To build a **real-time AI-powered command center** that enables NGOs to:

* Understand field conditions instantly
* Prioritize effectively
* Act faster and smarter

---

## 🏁 Conclusion

This project transforms NGO data workflows from:

> ❌ Manual, fragmented, and reactive

to:

> ✅ Automated, structured, and decision-driven

---

## 🤝 Contribution

Contributions, ideas, and improvements are welcome!

---

## 📜 License

This project is open-source and available under the MIT License.
