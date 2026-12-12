# RuntimeHospitals AI

**AI-Powered Hospital Assistance Platform.** *Intelligent Healthcare. Connected Hospitals. Smarter Assistance.*
Built by Team Runtime Error for CODERED'26.

People find a hospital, see whether it has a connected AI receptionist, and book and manage care in one place.
Each connected hospital's receptionist speaks English, Hindi and Hinglish, books, moves and cancels appointments,
gives queue, report and bill status, answers from that hospital's approved documents, and hands possible
emergencies to a nurse desk.

> **This is a demonstration prototype, not a clinically validated medical system.** It never diagnoses, prescribes
> or suggests treatment, and it cannot reliably detect every emergency. All hospitals, doctors and patients are
> fictional. Hospitals found through map search are shown with their public contact details only.

**The AI handles language. Checkable code handles decisions.**

## What is real and what is simulated

| Area | Status |
|---|---|
| Accounts, roles, sessions, password reset, booking, queue, tenant isolation, audit log | Real. Stored in the database. |
| Database | SQLite by default; **PostgreSQL** with Alembic migrations for anything shared. Both pass the full test suite. |
| Emergency detection | Real, deterministic rules that run before any AI. Not clinician-approved; cannot catch every wording. |
| Claude (language understanding and wording) | Real when you add your own `ANTHROPIC_API_KEY`. Without it an offline rule parser runs and the screen says so. Not exercised against the live API in this build, because no key was available. |
| Hospital search | OpenStreetMap by default, Google Places optional. Results are cached and attributed. Tested against recorded responses; the build sandbox could not reach the live services. |
| Phone verification by voice call | The code is made and checked on the server. **Simulated by default**: no call is placed and the page shows what the call would have said, labelled as a simulation. A real call needs Twilio credentials and `TELEPHONY_CONSENT_CONFIRMED=true`. Tested with mocks, not a live Twilio account. |
| Password-reset email | Simulated inbox in demo mode. Real email needs SMTP settings. |
| Appointment reminders, queue updates, follow-ups, confirmations (SMS, WhatsApp) | The scheduler and rules are real and tested. **Delivery is simulated** (shown on a demo phone, nothing is sent) until you set `MESSAGING_PROVIDER=twilio`, credentials and `MESSAGING_CONSENT_CONFIRMED=true`. |
| Text channel (inbound SMS / WhatsApp), phone calls through Twilio | Same assistant, same rules. Tested with a simulator and signed fake requests; **never run with a real Twilio account**. A caller cannot book by phone yet (the one-time code cannot be solved on a live call). |
| Pre-visit history and report files | Real and tested. For the nurse or doctor only; the assistant never reads it back or advises from it. |
| Live calls, audit log, value model, safety-rule sign-off | Real and tested. The value model is a calculator; a recorded safety review is a record, not a verification. |
| Speech in the browser | Uses the browser's own speech services (Chrome or Edge). Not tested with a real microphone in this build. |
| Speech by Sarvam (optional) | Off by default. The path from browser microphone to spoken reply is tested in a real Chrome with a fake microphone and a **fake** Sarvam; never with real speech or the real service. |
| Search by meaning, Claude with read-only lookups, FHIR, Redis | Optional adapters, off by default, tested against fakes. FHIR is not used for booking. |
| AI Model Lab (Adaption Labs) | The connection and credit estimates are real. **No dataset has been generated and no model trained yet**, because that spends credits and waits for the project owner's approval. The page shows exactly that. |
| 3D body explorer | Procedural, simplified illustrations made for this project. Educational only. Not a real anatomical model. |

## Run it

You need [Python 3.11 or newer](https://www.python.org/downloads/). Node.js is **not** needed: the built website is
included.

- **Windows:** double-click `run.bat`. **macOS / Linux:** `./run.sh`.
- Open <http://localhost:8000> in Chrome or Edge.

The first start creates a local SQLite database and fills it with fictional demo hospitals. More detail:
[docs/INSTALLATION.md](docs/INSTALLATION.md). Using PostgreSQL, Docker or a server: [docs/DEPLOYMENT.md](docs/DEPLOYMENT.md).

### Add your Claude key

None is included. Create a key at <https://platform.claude.com/settings/keys>, then run `connect-claude.bat`
(or `backend/scripts/set_key.py`). It saves the key to `backend/.env` and tests it. The key stays on the server.
Never paste a key into a chat, a commit or the frontend.

## Try it

Open the login page: in demo mode it has a **Demo access** panel for every role.

| Role | What to look at |
|---|---|
| Patient (`asha@patient.demo`) | `/account`: appointments with queue, reschedule and cancel; saved hospitals; reports and bills; notifications; settings |
| Receptionist | Dashboard, appointments, patients, doctors (read-only) |
| Nurse | Emergency monitor: alerts arrive live, with acknowledge |
| Hospital administrator | Doctors, hospital profile, approved information, team, **AI Model Lab** |
| Platform administrator | `/platform`: all hospitals, onboarding, "work as this hospital" |

A step-by-step script is in [DEMO_GUIDE.md](DEMO_GUIDE.md).

## What is in the app

- **Home:** cinematic landing page with a 3D neural-heart scene, hospital search, how it works, the 3D body explorer, services, languages, appointments and trust sections. Light and dark themes.
- **Hospitals:** search by city or location, real places via OpenStreetMap/Google, profile page for every hospital, per-hospital AI receptionist profile (name, departments, doctors, hours, languages, isolation statement) for demo-integrated hospitals only.
- **Accounts:** register with name, email, phone, password, preferred language; phone verification by voice-call code; login, logout, password reset, lockout, server-side sessions; five roles.
- **Booking:** hospital, department, doctor, date, free slot, details, phone verification, confirmation. The server rejects double bookings. History, upcoming, cancel, reschedule, live queue.
- **AI receptionist:** voice or typed, English / Hindi / Hinglish, tool-based (real database reads and writes), per-hospital knowledge base, emergency escalation.
- **Staff:** today's appointments, pre-visit history, automatic messages, live calls, audit log, safety-rule record, queue, doctor management, patient requests, emergency alerts, recent conversations and call summaries, and statistics (appointments per day and per department).
- **AI Model Lab:** real Adaption Labs state only (connection, credit estimates, dataset, runs, evaluation against the baseline, deployment).
- **Body explorer:** heart, liver, lungs, brain, kidneys with rotation, zoom, labelled regions and short educational text.

## Project layout

```
backend/    FastAPI app: routes/, services/, ai/, safety/, auth/, hospitals/, migrations/ (Alembic), tests/, seed.py
frontend/   React + Vite + Tailwind + Framer Motion + Three.js; frontend/dist is the built site
e2e/        Browser journeys (Playwright): python e2e/run_e2e.py
docs/       Installation, deployment, upgrade plan, testing, model training, assets, Adaption report
```

## Tests

```bash
cd backend
python -m pytest -q                    # about 520 tests, SQLite (a few minutes)
TEST_DATABASE_URL=postgresql+psycopg://user:pw@host/db_test MIGRATION_TEST_PG_URL=postgresql+psycopg://user:pw@host/db_migrate python -m pytest -q   # same suite on PostgreSQL (throw-away databases only)
cd ..
python e2e/run_e2e.py                  # 25 browser journeys; needs `pip install playwright`, Chrome, and the server running in demo mode
python e2e/run_speech_e2e.py           # microphone to spoken reply with a fake Sarvam and a fake microphone; starts its own servers
```

Results and the coverage of the 20 required scenarios: [docs/TESTING.md](docs/TESTING.md).

## Documents

[ARCHITECTURE.md](ARCHITECTURE.md) · [DEMO_GUIDE.md](DEMO_GUIDE.md) · [docs/INSTALLATION.md](docs/INSTALLATION.md) ·
[docs/DEPLOYMENT.md](docs/DEPLOYMENT.md) · [docs/UPGRADE_PLAN.md](docs/UPGRADE_PLAN.md) · [docs/TESTING.md](docs/TESTING.md) ·
[docs/MODEL_TRAINING.md](docs/MODEL_TRAINING.md) · [docs/model_lab/ADAPTION_EXPERIMENT_REPORT.md](docs/model_lab/ADAPTION_EXPERIMENT_REPORT.md) ·
[docs/ASSETS.md](docs/ASSETS.md) · [docs/FEATURES_FROM_DECK.md](docs/FEATURES_FROM_DECK.md)

## Safety and security notes

- Secrets live in `backend/.env` (ignored by git). The browser never receives an API key.
- Passwords are hashed with scrypt; one-time codes are stored only as keyed hashes and never logged.
- Every query for hospital data is automatically limited to the signed-in hospital (tenant isolation) and tested.
- Demo mode shows demo PINs on the login page. **Turn `DEMO_MODE` off for anything that is not a demonstration.** With it off, seeded demo accounts cannot sign in; create the first real administrator with `python backend/scripts/create_admin.py --email … --name …`.
- Do not use the demo data, the emergency rules or this app for real patient care.
