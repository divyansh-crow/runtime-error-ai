# Architecture

**The AI handles language. Checkable code handles decisions.**

## The platform

```
 Browser (React, Vite, Tailwind, Framer Motion, Three.js)
   public site · hospital discovery · booking · patient dashboard · voice assistant · staff screens · AI Model Lab
        │  HTTPS (cookie session; CSRF header)            │  WebSocket /ws/staff (live alerts, queue)
        ▼                                                 ▼
 FastAPI ────────────────────────────────────────────────────────────────────────────────────────────
   routes/        public · auth · hospitals · patient · intake · chat · channels · speech · appointments · live · governance · staff · admin · emergency · model_lab · demo
   auth/          scrypt passwords, server-side sessions, roles, lockout, throttles
   services/      booking · queue · dialogue (state machine) · otp · notifications · scheduler · intake · channels · alerts · knowledge ·
                  semantic + embeddings · lookup_tools · live_calls · sarvam + vad · twilio_* · fhir · readiness · templates
   ai/            understand: adapted model → Claude → offline rules        safety/  emergency rules, output guard
   hospitals/     places providers (OpenStreetMap, Google Places) and hospital directory
   voice/         telephony adapter (simulated, Twilio) used for verification calls
   adaption/      ledger.json: the record of what really happened on Adaption Labs
        │
        ▼
 SQLAlchemy 2 + Alembic ──► PostgreSQL (recommended) or SQLite (quick demo)
```

One process serves the API and the built website, and runs the scheduler for automatic messages as a background task. There
is no separate worker. Run **one** process, or run the scheduler in one only (see "Honest limits").

## One conversation turn

```
 mic → speech-to-text ── text ─────────► 1 safety rules ──(red flag)──► emergency workflow ─► nurse desk
 (browser)                                 │ no flag                        (alert, fixed script,    (WebSocket)
                                           ▼                                 task stopped)
                                         2 understand   adapted model → Claude → offline rules (first usable answer)
                                           ▼
                                         3 state machine  asks, verifies, decides
                                           ▼
                                         4 gated tools    this hospital's data / approved documents
                                           ▼
                                         5 word reply     fixed script, template, or Claude
                                           ▼
 speaker ◄─ text-to-speech ◄─ reply ──── 6 reply guard    rejects advice, invented figures or names
                                           ▼
                                         7 audit log
```

The call screen shows these steps for every reply ("How this answer was decided").

### Why the AI cannot do harm by itself

| Rule | Where it is enforced |
|---|---|
| The model has no tools and no database access. It returns a fixed JSON shape. | `ai/claude_client.py` |
| Every returned value is validated; anything malformed is dropped. | `_validate` |
| Actions run only in the right conversation state (verified phone, read-back, clear yes). | `Dialogue.gate` |
| If the model says "yes" and the rules hear "no", nothing happens. | `Dialogue._understand` |
| Safety rules run before any model. A model may raise an alarm, never cancel one. | `Dialogue.handle` |
| Emergency, confirmation, code and refusal wording is fixed text. | `FIXED` in `services/templates.py` |
| Other drafted wording is checked and discarded if it adds advice, numbers or names. | `safety/output_guard.py` |
| Phone numbers and codes are read by the server and removed before text goes to any model. | `Dialogue._understand`, `utils/redact.py` |

### Three ways to understand a sentence

1. **Adapted model** (`ai/intent_provider.py`): a small model trained on Adaption Labs, if one exists, passes evaluation, and
   `ADAPTED_MODEL_URL` is set. It only returns intent and details. The adapter speaks an OpenAI-style chat-completions
   protocol and does **not** assume Anthropic's Messages API. It is switched off today: no model has been trained.
2. **Claude** (`ai/claude_client.py`): structured output, validated. Also words non-critical replies.
3. **Offline rules** (`ai/nlu_rules.py`): a keyword parser. Always available, much narrower.

If one is missing, slow or not confident, the next takes over. None of them decides an emergency.

## Emergency handling

`safety/red_flags.yaml` holds categories with priorities (P1, P2). Matching is plain code. Negation is ignored on purpose
("no chest pain" still alerts), trading false alarms for fewer misses. A match saves an alert with a short summary and the
actions taken, pushes it to the nurse desk over WebSocket, plays a fixed message with the emergency number, and stops the
current task for the rest of the call. The emergency monitor is for nurses and administrators; receptionists see only alert
counts and titles on their dashboard.

**Limit:** a keyword list only catches wordings someone thought of. Passing the test phrases does not show it will catch
what a real caller says. A real deployment needs a clinician-owned list, evaluation on real call data, and staff who remain
the safety net.

## Multi-hospital design and tenant isolation

- `hospitals` has two kinds: **demo** (fictional, with a connected receptionist: doctors, departments, approved documents,
  staff) and **external** (a real place seen in a map search: contact details only, never a booking system).
- Every hospital-owned table has a `hospital_id` (`TenantMixin`). A SQLAlchemy `do_orm_execute` hook adds
  `hospital_id = <current>` to **every** SELECT in a session that has been scoped, and a `before_flush` hook stamps new rows
  and raises `TenantViolation` for a write to another hospital. Staff routes and the voice assistant only ever receive a
  scoped session. Routes that read across hospitals (a patient's own records, the platform console) are written
  explicitly and tested.
- A `Patient` record belongs to one hospital (unique per hospital and phone). A signed-in person (`User`) can be linked to
  one `Patient` per hospital; the patient dashboard reads only rows where `Patient.user_id` is that user.
- A platform administrator works "as" a hospital through the `X-Hospital` header. The server ignores that header for every
  other role (tested).
- Each hospital has its own knowledge base (`backend/knowledge/<slug>.yaml`) and the assistant only reads its own.

## Accounts and roles

| Role | Can |
|---|---|
| `patient` | own account, own records at any connected hospital, book/cancel/reschedule, save hospitals |
| `receptionist` | appointments, queue, patients, requests of their hospital; cannot open the emergency monitor, AI Model Lab or edit doctors |
| `nurse` | emergency monitor and queue of their hospital |
| `hospital_admin` | everything in their hospital, including doctors, profile, approved information, team and AI Model Lab |
| `platform_admin` | all demo hospitals, onboarding, acting as any hospital |

- Passwords: scrypt with a per-password salt; at least 8 characters with a letter and a number; never stored in plain text.
- Sessions: a random token in an HttpOnly, SameSite=Lax cookie; only its SHA-256 is stored; revocable server-side; expire.
- Cookie-authenticated writes also need the header `X-Requested-With: rh` (CSRF guard).
- Failed logins: generic error, 5 failures lock the account for 15 minutes, per-IP and per-account throttles.
- Staff routes use FastAPI dependencies (`staff_role`, `require(...)`, `require_roles(...)`); the browser menus mirror them but are not the enforcement.

## Phone verification by voice call

1. `POST /api/auth/phone/request-otp`: the **server** draws a 6-digit code with `secrets.randbelow`, stores only an HMAC-SHA256
   of it (keyed with `SECRET_KEY`) with an expiry (5 minutes), an attempt counter (5) and a resend cooldown (30 s); hourly
   limits apply per phone and per IP.
2. The telephony adapter (`voice/telephony.py`) delivers it. `simulated` (default) places no call: it keeps the script in
   memory for the demo page, which labels it "Simulated call. No real call was placed." `twilio` places a real call that reads
   the digits, and refuses to run unless Twilio credentials **and** `TELEPHONY_CONSENT_CONFIRMED=true` are set.
3. `POST /api/auth/phone/verify-otp` compares in constant time, counts attempts and burns the code on success.
4. The code is never logged, never returned by the API (except inside the simulated script in demo mode), and removed from
   any text sent to a model.

## Data (PostgreSQL or SQLite)

`users, user_sessions, password_reset_tokens, otp_records, patient_profiles, hospitals, hospital_staff, departments, doctors,
patients, appointments, queue, reports, bills, emergency_alerts, conversation_logs, conversation_turns, messages, waitlist,
service_requests, saved_hospitals, notifications, audit_log, meta, visit_preps, patient_documents, safety_reviews,
knowledge_embeddings, message_opt_outs`

- Schema changes are Alembic migrations (`backend/migrations`). The server runs `upgrade head` at start (`AUTO_MIGRATE`).
  A test checks that the migrations create exactly the schema the models describe, and that downgrade/upgrade round-trips.
- A database from the earlier prototype (tables but no migration history) is not migrated: it is renamed to
  `*.before-upgrade-<timestamp>` and a fresh one is created. On PostgreSQL such a database is refused with a clear message.
- Double booking is blocked by unique indexes in the database itself (one live appointment per doctor and slot, and per
  patient and slot), not only by a check in code. A lost race returns HTTP 409.
- Indexes cover the lookups the app does: hospital + date, doctor + date + time, user, phone, token hashes, alert status.

## Finding hospitals

`hospitals/places.py` has two providers behind one interface: OpenStreetMap (Nominatim for the place, Overpass for hospitals
around it) and Google Places. Results are normalised to a card (name, address, coordinates, distance, phone, website, rating
only if the provider supplies one, directions link, attribution) and cached for 10 minutes. A found place is saved as an
`external` hospital so it can have a profile page, but it has no doctors, no departments and no assistant. The UI never
claims otherwise. If the provider cannot be reached the page says so and the demo hospitals still work.

## Adaption Labs and the AI Model Lab

`adaption/ledger.json` is the record of what really happened on Adaption: connection check, credit estimates, dataset ids,
runs, evaluation, deployment. Only values that came back from Adaption (or that this project measured on held-out data)
are written. `/api/model-lab` (hospital administrators) returns it and the page draws it; an empty section means "has not
happened". Credentials are never in the ledger, the API response or the frontend. See [docs/MODEL_TRAINING.md](docs/MODEL_TRAINING.md).

## Frontend

React 19, React Router, Tailwind 4 with semantic colour variables (light and dark themes, no flash on load), Framer Motion
for page transitions, panels, lists, charts and form feedback (`MotionConfig reducedMotion="user"` honours the system
setting), Recharts for the Model Lab, Three.js through React Three Fiber for the hero scene and body explorer.
Pages are lazy-loaded, so the 3D code loads only where it is used; the 3D scenes pause off-screen and fall back to text
when WebGL is unavailable. Staff screens receive live updates over a WebSocket.

## Pre-visit history and report files

`services/intake.py`, `routes/intake.py`. A patient (signed in, or through a signed link in a reminder) records consent, writes a
history and uploads report files for **one appointment**. Text is stored as written, length-limited and cleaned; files are
identified by their first bytes (PDF, JPEG, PNG), limited in size and number, named by the server (never by the uploader) and kept
in `UPLOAD_DIR` outside the web root. Reads are limited to a nurse or hospital administrator of that hospital and every read
is audited without its content. A receptionist gets only a status (not started, shared, files). **The dialogue has no path to
this text**: it asks the intake questions in chat, but the answers are read by code only, masked in the transcript, and
go through the emergency rules first because an answer may describe an emergency.

## Automatic messages

`services/scheduler.py` runs every `SCHEDULER_INTERVAL_SECONDS` inside the server process (`asyncio` task, work done in a
thread). Each rule (reminders 24 h and 2 h before, a queue notice, a follow-up after a completed visit) selects due rows and
**claims** each with `UPDATE … WHERE sent_at IS NULL`; only the process whose update changed a row sends. `services/notifications.py`
chooses the channel from the patient's saved preference, skips numbers that replied STOP (recorded as "skipped") and hands the
text to the messaging provider (`simulated`, which records it, or `twilio`).

## Channels: text and phone

```
 Twilio ──signed POST──► routes/channels.py ──► services/channels.py  (find hospital by the number texted; STOP/START/HELP)
                                              └► services/voice_channel.py (TwiML <Gather>/<Say> loop for calls)
                                                        │
                                                        ▼
                               the same open_conversation + Dialogue state machine as the website
```

Signatures are checked first (`services/twilio_signature.py`), then the hospital is found by the number that was contacted
(`Hospital.messaging_number`, unique across hospitals). The sender's number is **not** identity: the voice-call code is still
needed to act on records. Text and phone conversations start without a transcript. `MessageOptOut` rows are per hospital and
number.

## Speech by Sarvam

```
 mic ─► browser (16 kHz PCM16) ─WebSocket─► routes/speech.py ─► services/vad.py (cut into utterances) ─► services/sarvam.py ─► Sarvam REST
                                                  │                                                                              │
 chat ◄── text (same as typing) ◄──────────────── transcript ◄──────────────────────────────────────────────────────────────────┘
```

The decision path is unchanged: the transcript is sent to `/api/chat/message`. Replies can come back as audio from
`POST /api/speech/speak`, with the browser's voice as the fallback. Everything is off until `SPEECH_PROVIDER=sarvam`, a key and
`SPEECH_CONSENT_CONFIRMED=true`; every call is rate-limited because each one costs money.

## Search by meaning, bounded tool use, FHIR

* **Search**: `services/semantic.py` merges keyword ranking (BM25 and trigram) with embedding similarity by reciprocal rank
  fusion. It can add and re-order; it never removes a keyword match. Falls back to keywords if the embedding service is down.
* **Claude with tools** (`services/lookup_tools.py`, `CLAUDE_TOOLS`): last resort when no passage matched; four read-only
  lookups, run through `Dialogue.gate`, at most 3 rounds and 5 calls; the answer must have used a tool and pass the output guard.
* **FHIR** (`services/fhir.py`): a guarded reader/writer and a connection test. Not wired into booking.

## Staff screens

`routes/live.py` (live calls, from an in-memory buffer of steps per conversation, `services/live_calls.py`),
`routes/governance.py` (safety-rule fingerprint and review record, `safety/fingerprint.py`), the audit endpoints in
`routes/staff.py`, the Connections panel (`services/readiness.py`, `GET /api/staff/connections`) and the browser-only value model.

## Swapping providers

* Speech: `frontend/src/voice/index.js` picks the browser's own speech or the server's (Sarvam) from `/api/speech/status`. To use
  another speech service, add a client like `services/sarvam.py` and a frontend object shaped like `sarvam.js`.
* Verification calls: add a class next to the Twilio one in `voice/telephony.py`.
* Messages: `services/messaging.py` has the provider interface (`simulated`, and `twilio` in `services/twilio_messaging.py`).
* Hospital system: `services/fhir.py` has the reader and writer; to use it, replace the functions in `services/hospital.py` and `booking.py`
  with calls to it (this was not done).
* Intent model: point `ADAPTED_MODEL_URL` at any OpenAI-compatible endpoint.

## Honest limits

- Prototype-level operations: run **one** server process. Redis (optional) shares rate limits and live notices, but the live-call
  step buffer and the scheduler stay per process. No HTTPS of its own, no backups. A hospital deployment needs all of that plus
  legal review under India's data protection law.
- Retrieval over approved documents is keyword plus character-similarity search; search by meaning is an optional adapter,
  tested only against a fake embedding model, with a similarity threshold that was not tuned on a real one.
- A caller on a live phone call cannot be verified (the one-time code cannot be solved there), so phone calls answer questions
  but cannot book or read records yet. Scheduled messages are English only.
- The voice-activity detector for Sarvam is simple energy-based code, weaker than a trained one.
- Kannada (shown in the original video) is not built. English, Hindi and Hinglish only.
- Real telephony, SMS, WhatsApp, Sarvam speech, embeddings, FHIR, email, live Claude and live map providers are implemented behind
  adapters and tested with mocks, fakes or recorded responses; they have not been exercised against the live services here.
