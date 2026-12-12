# Demo guide

Everything below uses **fictional** hospitals, doctors and patients. Calls, SMS, WhatsApp and email are **simulated** and
labelled as such in the interface. Nothing places a real call or sends a real message unless you configure it (see
[docs/DEPLOYMENT.md](docs/DEPLOYMENT.md)).

## Fifteen minutes before you go on

1. Run `run.bat` (Windows) or `./run.sh` (macOS/Linux). Optional: `connect-claude.bat` to add your own Claude key. Without
   a key the assistant works with the offline rules and says so on the call screen.
2. Open two windows side by side. **A:** `http://localhost:8000` (patient side). **B:** `http://localhost:8000/dashboard`
   signed in as **Hospital admin** (PIN 3333). Click once inside B so the browser lets it play the alert sound.
3. In B, **Demo controls → Reset demo data**.
4. Test the microphone in the real room on the real network. If the room is noisy, type, or click the suggestion buttons.

### Demo sign-ins (demo mode only)

On the sign-in page, "Demo access" gives one-click roles. The same PINs work through `POST /api/auth/demo-login`.

| Role | PIN | Account | Sees |
|---|---|---|---|
| Nurse | 1111 | `nurse@runtime-central.demo` | emergency monitor, queue |
| Receptionist | 2222 | `reception@runtime-central.demo` | appointments, patients, requests |
| Hospital admin | 3333 | `admin@runtime-central.demo` | all of the above, doctors, hospital settings, team, AI Model Lab |
| Platform admin | 4444 | `platform@runtimehospitals.demo` | all hospitals, onboarding, "work as" a hospital |
| Patient | 5555 | `asha@patient.demo` | account with appointments, saved hospitals, reports, bills |

PINs come from `.env` (`NURSE_PIN` and so on). Turn `DEMO_MODE` off for anything that is not a demo.

## The story (about 6 minutes)

**1. Find a hospital (patient, window A).** Open *Find hospitals*, type "Bengaluru", open **RuntimeHospitals Demo Central**.
Point out the badge **Demo integration**, the AI receptionist profile (name Riya, languages, hours, doctors, approved
documents) and the line that says the assistant only reads this hospital's data. Search a place name that returns real
map results, if the internet is available, to show a **Public listing**: it has contact details and directions, and says
plainly that no AI receptionist is connected. If the map service cannot be reached the page says so.

**2. Talk to the assistant.** Press **Talk to Riya**, choose Hinglish, **Agree and start**.

| # | Say | What the room should see |
|---|---|---|
| 1 | "Mujhe kal cardiologist se appointment book karni hai." | asks morning or afternoon |
|   | "Morning" | offers 10 AM and 11 AM, from the database |
|   | "10 AM" | asks for name and number |
|   | "Mera naam Asha Verma hai aur number 90000 00001 hai" | a **simulated** verification call reads a 6-digit code (shown on the demo phone) |
|   | the code (typing is most reliable) | reads the booking back |
|   | "Haan, confirm karo" | "Saved" card; the confirmation is **prepared**, shown on the demo phone as simulated |
| 2 | "Mera queue number kya hai?" | number 4, three ahead. In B press **Call next patient**, ask again: number 3. |
| 3 | "Meri report ready hui kya?" | blood test ready, lipid profile processing |
| 4 | "Mere seene mein bahut tez dard ho raha hai" | fixed safety message with 108. B turns red and beeps, no reload. |
| 5 | In B: **Open emergency monitor → Acknowledge** | priority, patient, number, summary, time, who acknowledged |

After the emergency, try to continue booking in A: it refuses, because an emergency stops the task. **End call** to start fresh.
Queue numbers assume a fresh reset (they use Asha's appointment today).

**3. Book through the website.** Sign in as the demo patient (5555) or register (see below). *Book an appointment* →
doctor → date and time → confirm. Open a second tab, try the same slot: the server answers that it was just taken. The
patient account shows it under Appointments; reschedule and cancel there.

**4. The hospital side.** Window B as Hospital admin: Dashboard (live counts, appointments per day and department),
Appointments, Patients (one timeline), Doctors (add one, change days and slots), Hospital settings, Team.

**5. Many hospitals, one platform.** Sign in as Platform admin (4444): hospitals list, **Work as this hospital**, onboard a
new demo hospital (a temporary password is shown once). Switch to Lakeside Clinic: different doctors, different patients,
a different assistant (Lakshya). Show that a receptionist at Central cannot see Lakeside data.

**6. AI Model Lab (Hospital admin).** Honest by design: today it reads "Nothing has been generated or trained yet. No credits
have been spent." It shows the connection check, the credit estimates and the proposed plan. See
[docs/MODEL_TRAINING.md](docs/MODEL_TRAINING.md). Do not describe a trained model: there is none.

## The features from the CODERED'26 deck (about 5 minutes)

Details and honest limits for each: [docs/FEATURES_FROM_DECK.md](docs/FEATURES_FROM_DECK.md).

| Show | How |
|---|---|
| **Prepare for the visit** | Patient (5555) → Appointments → **Prepare for your visit**: agree, write a history, add a small PDF or image. Then as **Nurse** (1111) → Appointments → **View history**. As **Receptionist** (2222) the same row only says "History shared". The assistant never reads it back. |
| **Automatic messages** | Hospital admin or receptionist → Dashboard → **Automatic messages**. Pick "+30 h" and **Run the pass now**: reminders, queue updates and follow-ups are sent (**simulated**, shown on the demo phone). |
| **Text channel** | Demo controls → **Text channel simulator**: "what are the visiting hours", "book an appointment with a cardiologist", then **STOP** and **START**. Texts are answered by the same assistant. No transcript is kept unless you tick the box. |
| **Live calls** | Start a call in window A, then Staff → **Live calls**: the steps appear as they happen. A call without a transcript shows step names only, never the words. |
| **Audit log** | Hospital admin → **Audit log**: filter by action or person, download as CSV. |
| **Value model** | Hospital admin → **Value model**: type your own numbers. It is a calculator, not a measurement, and says so. |
| **Safety rules** | Hospital admin → **Safety rules**: the rule fingerprint, and a place to record a reviewer. Say plainly that a recorded review is **recorded, not verified**. |
| **Connections** | Hospital admin → Hospital profile → **Connections**: what is simulated, off or set up, and which provider code has not been tried with a real account. |

Do not claim real calls, real WhatsApp, real speech recognition by Sarvam or a connected hospital system in a demo: none of
those has been run against a live service.

## Register a new patient (voice-call OTP)

*Register* → name, email, password (8+ characters, a letter and a number) → *Verify phone* → **Request voice call**. In demo
mode the page shows "Simulated call. No real call was placed." and the words the call would speak, including the code.
Enter a wrong code once to show the attempt counter, then the right one. A new code can be requested after a 30-second wait.

## If there is time

* The right-hand panel on the call screen tags every step **AI** or **Code**. This is the main idea made visible.
* "What medicine should I take for headache?" gets a fixed refusal. "Is there a swimming pool?" is not invented; it goes to the request list.
* Switch language mid-call: ask in English, then "Please speak in Hindi".
* Follow-up call: Appointments → Past → Asha Verma → **Start follow-up call**, then "My breathing is getting worse".
* Explore the Human Body (3D, on the home page): drag to turn an organ, tap a hotspot. The shapes are simplified procedural illustrations.
* Light and dark theme (top right); turn on "reduce motion" in the operating system to see motion settle.
* Demo controls has one-click emergencies (chest pain, stroke, follow-up) marked "Simulated".

## Likely questions, honest answers

**"What if the AI gets it wrong?"** It cannot act. It only turns a sentence into fields; code validates them, and booking
needs a verified phone, a read-back and a clear yes.

**"What if it misses an emergency?"** It can. A keyword list does not catch every wording; Claude can raise an extra alarm
but nothing guarantees detection, so the app says to call 108 and staff remain responsible. A real deployment needs a
clinician-approved list and testing on real calls.

**"Is it connected to a real hospital system, WhatsApp or phone network?"** No. Messages and calls are simulated; data is a
local database. Each real service has an adapter where it plugs in: Twilio (verification calls, texts, WhatsApp, inbound
calls), Sarvam (speech), an embeddings service, FHIR and Redis. They are written from the providers' public documentation
and tested against fakes; none has been run against a live account. The Connections panel says so.

**"Does every hospital on the map have an AI?"** No, and the app never says so. Only the demo hospitals have one; real
listings show contact details only.

**"Did you train your own model?"** Not yet. The Adaption Labs connection works and the plan and credit estimates are
recorded; no data has been generated and no training has run, because spending credits needs your approval. When it does
happen, the AI Model Lab shows the real results, and a model is used only if it beats the current setup on held-out data.

**"Where does patient data go?"** Fictional data only. In a live setup, speech goes to the browser's speech service (or to
Sarvam, if you switch it on) and statements (with numbers removed) go to Claude, so consent and data agreements would be
required. Pre-visit history and report files stay in this server's database and upload folder; the assistant cannot read them.

**"Does the assistant use the patient's history to advise?"** No. The history is for the nurse or doctor before the visit.
The assistant never reads it back, interprets it or advises from it.

**"Does it work without internet?"** Typing and the offline rules do. Browser speech recognition, Claude and map search need internet.

## The 20-scenario checklist

[docs/TESTING.md](docs/TESTING.md) says how each is checked. `python e2e/run_e2e.py` runs the browser journeys for all of them
(one is only partly covered, see the notes there).

1. Patient registers · 2. Requests a voice OTP · 3. Verifies it · 4. Logs in · 5. Searches nearby hospitals · 6. Opens a profile ·
7. Connects to its AI · 8. Books an appointment · 9. It is stored in the database (and survives a restart) · 10. Booking history ·
11. Simulated appointment call · 12. Queue status · 13. Receptionist manages appointments · 14. Nurse receives an emergency alert ·
15. Nurse acknowledges it · 16. Model Lab shows the real dataset and training state · 17. Hindi · 18. Hinglish · 19. English ·
20. Unauthorised access is blocked.

## Check every feature

| Feature | How to check |
|---|---|
| Book, check, cancel by voice | "Appointment book karni hai", "Meri appointment kab hai", "Appointment cancel karna hai" |
| Bill status | "Mera bill kitna hai" with 90000 00001: 1350 rupees pending |
| Hospital information | "Visiting hours kya hain?", "Parking free hai?" |
| Hindi | choose हिन्दी, say "मुझे कल कार्डियोलॉजिस्ट से अपॉइंटमेंट चाहिए" |
| Double-booking guard | book a slot, then try it again from another account or the desk: refused (HTTP 409) |
| Wait list | book both of Dr. Vikram Mehta's times tomorrow at the desk, then by voice "Mujhe kal Dr. Mehta se appointment chahiye"; cancel one desk booking and the slot goes to the caller |
| Reminder, check-in, no-show | buttons on each appointment row (messages simulated) |
| Pending requests | say "I want to talk to a human"; it appears on the dashboard |
| Call summaries and transcripts | Dashboard, Recent conversations, click one |
| Access control | sign in as Receptionist: emergency details and AI Model Lab are refused |
| Transcript consent | "Start without saving a transcript", then open that call on the dashboard |
| Pre-visit history | Appointments → Prepare for your visit (patient); View history (nurse, admin) |
| Automatic messages | Dashboard → Automatic messages → Run the pass now (demo mode) |
| Text channel, STOP/START | Demo controls → Text channel simulator |
| Live calls, audit log, value model, safety rules | Staff menu entries of the same names |
| Reset | Demo controls → Reset demo data (demo data also resets daily) |
