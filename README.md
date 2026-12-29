# Syntropy

Syntropy helps NGOs turn reports from the field into action. Volunteers send a photo, voice note, PDF or a few words;
Gemini works out what is needed and how urgent it is; coordinators see it on a map and send the right people.

It is made for everyday community needs such as water, health, food, shelter, schooling and safety, as well as
emergencies. The demo shows Bengaluru.

## What it does

- **Reports in any form:** photos, handwritten notes, voice recordings, PDFs and text.
- **Priorities:** each report gets a type of need and a score, checked against humanitarian standards.
- **Map and list:** search, filter, edit and follow every incident until it's resolved.
- **Teams:** suggests one lead and two supporters by skill and distance, with a briefing.
- **Volunteer app:** missions, nearby incidents and reporting on Android or in a browser, also without signal.
- **Files and analytics:** photos grouped by need, and an overview of what is happening.
- **Real data and a demo:** separate, with a switch at the top of the app.

## How it works

```
Volunteer app / dashboard (Flutter)
        ↓  photo, voice, PDF, text + position
FastAPI server  →  Gemini (keyword scoring if it is unavailable)
        ↓
SQLite on the server (or Firestore)  →  priorities, map, team suggestions
```

| Folder | Contents |
|---|---|
| `app/` | The server: `routes/` (API) and `services/` (analysis, matching, storage, accounts) |
| `ngo_dashboard/` | The Flutter app for coordinators and volunteers |
| `reference_data/` | Humanitarian standards and scoring examples |
| `uploads/` | Demo files and photos (sources in `uploads/sample_photos/CREDITS.md`) |
| `tests/`, `tools/` | Server tests, and the ready-built web app |

## Setup

You need [Python 3.11 or newer](https://www.python.org/downloads/) (on Windows, tick "Add python.exe to PATH") and
internet access the first time.

```bash
git clone https://github.com/QuantumLag/Syntropy.git
cd Syntropy
```

- **Windows:** double-click `start.cmd`, or run `.\start.ps1`.
- **macOS or Linux:** run `./start.sh`.

The first start installs what's needed, which takes a few minutes. Choose **Demo** at the top to look around.

For Gemini analysis, copy `.env.example` to `.env` and add your own free key from
[Google AI Studio](https://aistudio.google.com/apikey). Everything else works without it.

**Already have a copy?** Close the Syntropy window, run `git pull`, and start it again. If the browser still shows
the old app, reload the page once.

One address serves everything: http://localhost:8000. Your account decides what you see.

### First start

The app asks for the name of your organisation and creates the first account. In a browser on the computer
that runs the server nothing else is needed; from any other device it also asks for the setup code printed
in the server's window, so nobody else can claim your server.

That first account is an **admin**. Under **Settings** admins add other coordinators, set where the
organisation works, and download backups. Everyone can change their own password.

### Real data and the demo

The switch at the top of the app moves between two sets that never mix:

- **Real data**: starts empty, in `data/live.db` (or Firestore, if a key is configured).
- **Demo**: sample incidents around Bengaluru and fictional volunteers, in `data/demo.db`.

It only changes what *you* see, so you can show the demo while volunteers keep sending real reports. The demo
needs no account, which means anyone who can open the app can open it. `DEMO_MODE=off` removes it.

### Backups

- The server keeps a daily copy of the database for 14 days in `data/backups/`.
- **Settings → Full backup** downloads the database and all files. Store it on another device; it contains
  personal details.
- `python -m app.manage restore <file>` puts a backup back (stop the server first; the current data is kept
  beside it), and `python -m app.manage reset-password <username>` helps an admin who is locked out.

### When Gemini is unavailable

Reports are saved at once with keyword scoring and stay in line. The server tries again every five minutes and
replaces the scores when Gemini answers, without touching anything a person has edited.

### Volunteers

**Volunteers → Add** creates one account; **Import** reads an Excel or CSV file with the columns
Name, Phone, Skill, Experience, Area, Languages, Equipment (only Name is required). Everyone gets their
own username and password, shown once. Open a volunteer to edit them, set a new password or remove them.

### Locations

A position comes from the phone's GPS, coordinates written in the report, a place-name lookup, or a
coordinator marking the map, and the app says which. If a name can't be found, or fits several distant
places, the report says **Location not confirmed** and no distance is shown.

Lookups send the place name, nothing else, to OpenStreetMap's Nominatim, at most one per second.
Places in your organisation's area (**Settings → Organisation**) come first, and incidents outside it are marked.
Set `GEOCODER_URL=off` to stop this, or point it at your own server.

### Volunteers on phones

1. Start the server on a computer on the same Wi-Fi. If phones can't connect, allow port 8000
   through Windows Firewall; `start.ps1` prints the command.
2. In the dashboard open **Settings** and scan the QR code with the phone. It opens `/get`.
3. **Android:** install the app from that page (the computer needs an app built with `-BuildApk`), or use the browser. **iPhone:** use the page in Safari.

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

### Changing the app

Running Syntropy doesn't need Flutter, because `tools/web_app.zip` holds the ready-built web app. To change the
app itself, install Flutter 3.47.5, edit `ngo_dashboard/`, then:

```powershell
.\start.ps1 -Build      # rebuild the web app, and refresh tools/web_app.zip (commit it too)
.\start.ps1 -BuildApk   # rebuild the Android app (also needs Android Studio)
.\start.ps1 -Public     # also reachable from anywhere over HTTPS (needs cloudflared)
```

On macOS or Linux: `flutter build web --no-web-resources-cdn` in `ngo_dashboard`, then `python tools/web_app.py pack`.

> **Windows note:** if your Flutter SDK path contains a space (e.g. `C:\Users\First Last\flutter`),
> `flutter build web` fails in a native-asset build hook. Run Flutter via the 8.3 short path
> (`C:\Users\FIRSTL~1\flutter\bin\flutter.bat`) — `start.ps1` does this automatically.

### Hosting it for real

A server with Docker and a domain name pointing at it is enough:

```bash
cp .env.example .env        # fill in GEMINI_API_KEY, SITE_ADDRESS, PUBLIC_URL and COORDINATOR_PASSWORD
docker compose up -d --build
```

Caddy gets and renews the HTTPS certificate. Data lives in the `data` volume. Copy a full backup elsewhere
regularly. Point an uptime monitor at `/health`.

### Signing the Android app

Without your own key the app is signed with the debug key of the computer that built it. That works for trying
it out. Before giving it to real volunteers, make a key once and keep it safe:

```bash
keytool -genkey -v -keystore syntropy.jks -keyalg RSA -keysize 2048 -validity 10000 -alias syntropy
```

Then create `ngo_dashboard/android/key.properties` (git ignores it) with `storeFile` (full path), `storePassword`,
`keyAlias` and `keyPassword`. A phone that has the debug-signed app must uninstall it first, which deletes reports
it hasn't sent yet, so do this before the first real use.

### Tests

```bash
pip install -r requirements-dev.txt && python -m pytest
cd ngo_dashboard && flutter test
```

GitHub runs these, builds the web app and starts the Docker image on every push (`.github/workflows/checks.yml`).

### Configuration (`.env`, see `.env.example`)

| Variable | Purpose |
|---|---|
| `GEMINI_API_KEY` | Google AI Studio key. Without a working key the app runs in **offline mode** (keyword-based scoring; images/audio can't be transcribed). |
| `GEMINI_MODEL` | Defaults to `gemini-2.5-flash-lite`. |
| `NGO_MISSION` | `Emergency` boosts WASH/Health priority ×1.2. |
| `COORDINATOR_USERNAME`, `COORDINATOR_PASSWORD` | Create the first admin on a hosted server, instead of the setup screen. |
| `DEMO_MODE` | `off` removes the demo. |
| `GEOCODER_URL`, `GEOCODER_COUNTRY` | Place lookup server (`off` disables it), and an optional country limit such as `in`. |
| `PUBLIC_URL` | Address phones use when the server is hosted publicly. |
| `FIREBASE_KEY_PATH` | Service-account JSON (default `firebase_key.json`). **Optional**: keeps real data in Firestore. Demo data always stays local. |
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
| POST | `/reports/{id}/status` | `pending_review` (reopen) / `resolved` |
| POST | `/reports/{id}/updates` | Volunteer progress and notes; safe to retry with the same `client_id` |
| POST | `/sync/bundle` | Import a file of unsent work from a volunteer's phone |
| PUT | `/reports/{id}/location` | Set a position: `{"location": "place name"}` or `{"latitude", "longitude"}` |
| GET / POST | `/volunteers` | Volunteer registry / add one (returns the password once) |
| POST | `/volunteers/import` | Add volunteers from a `.csv` or `.xlsx` file |
| PUT / DELETE | `/volunteers/{id}` | Edit / remove |
| POST | `/volunteers/{id}/password` | Set a new password and sign the volunteer out |
| POST | `/auth/setup` · `/auth/demo` · `/auth/password` | First account · open the demo · change your password |
| PUT / DELETE | `/reports/{id}` | Correct an incident / delete it with its file |
| POST | `/reports/{id}/analyse` | Run the Gemini analysis again |
| GET / POST | `/staff`, PUT / DELETE `/staff/{id}` | Coordinator accounts (admins) |
| GET / PUT | `/organisation` | Name and working area |
| GET | `/activity` | Who did what |
| POST | `/exports/{file}/link` | Short-lived link to `incidents.csv`, `volunteers.csv` or `backup.zip` |
| GET | `/files/search?query=` · `/files/{id}/download` | Raw-file vault |
| GET | `/health` · `/system` | For uptime checks · datastore and AI status |

## Not included yet

Push notifications, SMS or email alerts, and sending from the phone while the app is closed.

## License

MIT.
