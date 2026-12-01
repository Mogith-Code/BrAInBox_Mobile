# BrAInBox viva runbook (demo mode)

Demo mode (`--dart-define=DEMO_AI=true`) makes the student app answer its AI features from
**saved examples bundled in the app** instead of calling Gemini. Everything else (Firebase
sign-up, sign-in, email code, syllabus, practice, insights, community...) still uses the
real backend and database. A small **"Demo data"** ribbon is always visible in the
bottom-left corner while demo mode is on.

How it works, in one line: `ApiClient` gets one extra interceptor
(`apps/mobile/lib/app/demo/demo_ai_interceptor.dart`) that answers the AI routes listed in
[ai-route-audit.md](ai-route-audit.md) from `apps/mobile/assets/demo/`, after a normal
3–5 second loading state, and lets every other request through unchanged.

---

## 1. What we tell the examiners

> "Our AI features run on the free tier of Google Gemini, which is often slow or rate limited.
> So that the demo does not hang, this build is in **demo mode**: the AI features return
> saved example outputs that are bundled in the app. You can see the 'Demo data' label in
> the corner. Sign-in, the email code, the database and every non-AI feature are live. We
> can switch demo mode off and show a real AI request if you would like."

Be ready to say plainly: the saved examples were written for the demo and are being checked
by a Biology teacher (see [content-review.md](content-review.md)); they are not live AI output.

---

## 2. Setup from a fresh clone

Windows, PowerShell. Folder and SDK paths **with spaces** break `flutter test` on Windows;
see "Paths with spaces" below.

```powershell
git clone https://github.com/Mogith-Code/BrAInBox_Mobile.git
cd BrAInBox_Mobile
git switch demo/viva
dart pub global activate melos 7.8.1          # adds melos.bat to %LOCALAPPDATA%\Pub\Cache\bin
$env:Path = "$env:LOCALAPPDATA\Pub\Cache\bin;$env:Path"
melos bootstrap
melos run gen
```

### Private files (never commit them, never paste their contents in chat)

| File | Why | Ask |
|---|---|---|
| `apps/mobile/lib/firebase_options.dart` | Real Firebase config. Without it the app shows "Firebase not configured" and **sign-in is disabled** | The team member who owns the Firebase project (`flutterfire configure`) |
| `apps/mobile/android/app/google-services.json` | Used by the release workflow | Same person |
| `apps/mobile/android/key.properties` + upload keystore | Signed release APK (without it the APK is signed with the debug key: fine for the viva phone, not for the Play Store) | Whoever holds the release keystore |
| Backend `.env` | Backend secrets | Backend owner |

`melos bootstrap` creates a **stub** `firebase_options.dart` if the file is missing. The stub
compiles but disables sign-in, so check you have the real one before the viva.

---

## 3. Build, install and run

### A. Demo APK for the viva phone (hosted HTTPS backend)

Release builds allow **HTTPS only**. You need the hosted API address.

```powershell
cd apps\mobile
flutter build apk --release --dart-define=API_BASE_URL=https://<your-api-host>/api/v1 --dart-define=DEMO_AI=true
adb install -r build\app\outputs\flutter-apk\app-release.apk
```

Name the file so nobody mixes it up: copy it to `BrAInBox-DEMO-<date>.apk`. Do not commit APKs.

### B. Local fallback (no hosted backend): debug build on an emulator or USB phone

Clearly a fallback: debug build, local backend on the laptop.

```powershell
# Backend (in the backend repo), AI service NOT started:
#   set AI_SERVICE_URL to a closed port in THIS shell only, so no AI call can hang
$env:AI_SERVICE_URL = "http://127.0.0.1:59999"
python -m uvicorn api.main:app --host 0.0.0.0 --port 8000

# App
cd apps\mobile
flutter run --debug --dart-define=DEMO_AI=true --dart-define=API_BASE_URL=http://10.0.2.2:8000/api/v1
```

`10.0.2.2` is the emulator's name for the laptop. For a USB phone use
`adb reverse tcp:8000 tcp:8000` and `API_BASE_URL=http://127.0.0.1:8000/api/v1`.

### C. Back to normal mode

Build or run **without** `--dart-define=DEMO_AI=true`:

```powershell
flutter build apk --release --dart-define=API_BASE_URL=https://<your-api-host>/api/v1
flutter run --debug --dart-define=API_BASE_URL=http://10.0.2.2:8000/api/v1
```

With the flag off: no "Demo data" ribbon, no demo interceptor, no seed files read, and AI
requests go to the backend exactly as before. `DEMO_AI` and `USE_FAKE_API` cannot be combined
(the app stops at start-up with a clear error).

---

## 4. 10-minute viva script (tested prompts)

Prepare a demo account the day before (sign up, email code, profile, diagnostic). Sign in
before the viva starts.

| Min | Show | Do / type | Expected |
|---|---|---|---|
| 0:00 | Label | Point at the **Demo data** ribbon, say the line from section 1 | – |
| 0:30 | Sign-in (live) | Already signed in; optionally sign out and back in | Real Firebase sign-in |
| 1:00 | Home (live) | Scroll | Real streak, mastery, today's plan |
| 1:30 | Diagnostic result (live) | Home → diagnostic result | Real score and summary |
| 2:00 | Syllabus (live) | Learn → Unit 6 Genetics → 6.1 Mendelian inheritance | Real units and topics |
| 2:30 | Notes | Generate notes, then short notes | ~4 s loading, then notes on Mendel's laws |
| 3:30 | Ask BrAInBox | `What is osmosis?` | Answer about water potential and a partially permeable membrane |
|  |  | `tell me something about plants` | A saved answer + "Showing the closest saved example." |
|  |  | `Who won the cricket world cup?` | "I couldn't find this in the approved Biology notes…" |
| 5:00 | Visuals | Generate: `structure of a nephron`, `the nitrogen cycle`, `stages of mitosis` | ~4 s, then a labelled diagram (works with mobile data off) |
| 6:00 | Model paper | Units 2 and 6, 10 MCQ, 1 structured, 1 essay → answer → submit | Paper with 12 questions; marks, topic breakdown, explanations |
| 7:30 | Written answer | Evaluation → "Describe the stages of aerobic respiration…" → paste the good, then poor sample (`viva.json` → `demo-viva-1` → `samples`) | Good scores high, poor scores low, missing points listed |
| 8:30 | Handwritten | Same list → "Explain how urine is formed…" → photo of `assets/demo/ocr/handwritten_answer.png` (copy it to the phone gallery) → check text → submit | The prepared text appears, then marks |
| 9:15 | Community | Create post: title `Dihybrid cross`, body `How do I get the 9:3:3:1 ratio?` | Topic suggestion "Monohybrid & dihybrid crosses" |
| 9:45 | Insights, Next steps, Study plan (live) | Open each | Real data |

Copy the OCR photo to the phone before the viva:
`adb push apps\mobile\assets\demo\ocr\handwritten_answer.png /sdcard/Pictures/`

---

## 5. Pre-viva checklist

- [ ] Phone charged (>80 %), charger and USB cable in the bag
- [ ] Internet on the phone works (sign-in and live features need it)
- [ ] Hosted backend awake: open `https://<your-api-host>/docs` a few minutes before
- [ ] Demo account signed in, diagnostic done, Home shows data
- [ ] Installed APK is the **DEMO** build (ribbon visible) and the right date/version
- [ ] OCR photo in the phone gallery
- [ ] A screen recording of the whole script on a laptop as a backup
- [ ] The normal-mode APK on the laptop too, in case examiners ask for a live AI call

---

## 6. If something fails

| Problem | What to do |
|---|---|
| No internet | Demo AI screens still work once you are signed in (they need no network). Live screens show the offline banner. Use phone hotspot, or play the backup recording |
| Backend down / slow | Demo AI features keep working; live screens show an error with Retry. Switch to the local fallback (section 3B) or the recording |
| Firebase / email code fails | Sign in with the prepared demo account (already verified). If sign-in itself fails, explain and use the recording |
| App crashes | Reopen it: demo items reset, the account stays signed in. Repeat the last step |
| A demo answer looks wrong | Say it is a saved example and move on; note it for the content review |

---

## 7. Known limitations (plain)

- Demo answers are **saved examples written for the demo**, not live AI. They have **not yet
  been checked by a teacher** ([content-review.md](content-review.md)).
- Matching is by keywords. An unusual question gets the closest saved answer with the note
  "Showing the closest saved example."
- Handwriting OCR always returns the prepared sample text. **It does not read the photo.**
- Written-answer marks come from keyword coverage of saved rubrics. Correct answers in
  unusual wording can score lower.
- Things you make in demo mode (papers, visuals, uploads, notes, marked answers) live in the
  app's memory only. They disappear when the app restarts and are never saved to the database.
- Uploaded files are not sent anywhere; the summary is a saved example.
- **Real past papers** in demo mode: MCQs are marked by the backend as normal, but there are no
  AI explanations and written answers are not marked (they score 0). Use the generated model
  paper for written marking.
- Home's "next best action", the diagnostic summary and community post moderation still go
  through the backend, which tries the AI first and then uses its own template. Run the viva
  backend with the AI service unreachable so these are instant (section 3B). With AI off,
  new community posts are held as "pending" (visible only to the author).
- The demo assets (about 1.4 MB) are bundled in every build, but only read when `DEMO_AI=true`.
- Admin portal AI features are not covered by demo mode.

---

## 8. E2E check (for the team, before the viva)

Automated checks:

```powershell
melos run format:check
melos run analyze
melos run test
cd apps\mobile
flutter test integration_test/demo_viva_path_test.dart -d <device> --dart-define=DEMO_AI=true
```

Full check against a real local backend and a **disposable** database (never the shared one):

1. `docker run -d --name bb-viva-demo-db -e POSTGRES_USER=demo -e POSTGRES_PASSWORD=demo_local_only -e POSTGRES_DB=brainbox_demo -p 127.0.0.1:55432:5432 pgvector/pgvector:pg15`
2. In the backend repo, in one shell only (do not edit `.env`):
   `$env:DATABASE_URL="postgresql+asyncpg://demo:demo_local_only@127.0.0.1:55432/brainbox_demo"`,
   `$env:AI_SERVICE_URL="http://127.0.0.1:59999"`, `$env:DEV_LOGIN_ENABLED="true"`, `$env:ENVIRONMENT="dev"`,
   then `alembic upgrade head`, `python scripts/seed_dev.py --with-samples`, `python scripts/seed_learn.py`,
   `python -m uvicorn api.main:app --host 0.0.0.0 --port 8000`.
3. Register the local test student (`Authorization: Bearer dev-token`, accepted only from this
   computer): `POST /auth/register`, `PATCH /profile`, `POST /profile/complete`, and do the diagnostic.
4. Record row counts of `ai_jobs, papers, notes, visuals, evaluations, uploads`.
5. `flutter test integration_test/demo_local_backend_e2e_test.dart -d <device> --dart-define=E2E_LOCAL_BACKEND=true --dart-define=DEMO_AI=true --dart-define=API_BASE_URL=http://10.0.2.2:8000/api/v1`
6. Compare row counts (AI tables must not grow) and check the backend log has no `/learn/ask`,
   `/visuals/generate`, `/papers/generate`, `/evaluations` POST or `/sync/` AI calls from these flows.
7. `docker rm -f bb-viva-demo-db` when done.

### Paths with spaces (Windows)

If `flutter test` fails with "Building native assets for package:objective_c failed", the
repo or Flutter SDK path contains spaces. Map the repo to a drive letter and use short paths:

```powershell
subst R: "D:\path with spaces\BrAInBox_Mobile"
$env:PUB_CACHE = "<short 8.3 path to Pub\Cache>"
cd R:\apps\mobile; <short path to flutter.bat> test
subst R: /D
```
