# Solace

A calm, private space for journaling, tracking your mood, and talking things
through with **Alex**, an AI companion. Solace is a Flutter app for Android
with a Firebase backend and a small TypeScript server for the AI features.

> Solace supports everyday wellbeing. It is not therapy, a diagnosis tool, or
> a crisis service. Alex is an AI and can get things wrong. If you might be in
> danger, contact your local emergency number or a crisis line
> ([findahelpline.com](https://findahelpline.com)).

## Features

- **Home**: a daily quote, today's mood (or a quick check-in), a daily
  writing goal with the week at a glance, your latest reflection, recent
  entries and quick actions. A floating Alex shortcut you can drag anywhere.
- **Journal**: entries with a title, mood, category and tags; search, filters
  and sorting; drafts saved on the device as you write; swipe to delete with
  undo.
- **Mood**: one-tap check-ins with emotions and notes, a calendar of past
  days, and a nightly AI reflection on each day.
- **Talk (Alex)**: chat in two modes, *Friend* (casual and warm) or
  *Psychologist-inspired* (calmer, structured ideas, not therapy). Alex
  remembers things you share, and you can see, correct or delete every
  memory. Crisis resources are always one tap away.
- **Privacy**: hide entry previews, export all your data as one file, delete
  all your data or your account (password-confirmed). See
  [docs/data-protection.md](docs/data-protection.md).
- **Notifications**: optional daily reminder, weekly summary and gentle
  nudges, never including your journal text.
- **Appearance**: light, dark or system theme, from the launch screen on.
- **Navigation**: swipe left and right between Home, Journal, Mood, Talk and
  You, or use the bottom bar.

## Tech stack

| Part | Technology |
| --- | --- |
| App | Flutter (Dart), `flutter_bloc` for state, `flutter_animate` |
| Auth and data | Firebase Authentication (email and password), Cloud Firestore with offline persistence |
| Backend | TypeScript on Node 22: an Express server on Vercel, also exported as Cloud Functions |
| AI | [Groq](https://groq.com) (`openai/gpt-oss-120b` by default) for Alex's replies, memories and daily reflections |
| Quotes | [API Ninjas](https://api-ninjas.com) |
| Notifications | `flutter_local_notifications` (scheduled on the device) |

## How it fits together

```
 Flutter app ──(security rules)──▶ Cloud Firestore   journals, moods, settings
      │                                  ▲
      │ Firebase ID token                │ Admin SDK
      ▼                                  │
 Backend (Vercel /api/*) ────────────────┘   chats, memories, reflections, quotes
      │
      ├──▶ Groq            Alex replies, memory updates, nightly reflections
      └──▶ API Ninjas      daily quote
```

The app reads and writes the user's own journals, moods and settings directly,
under Firestore security rules (`firestore.rules`). Anything involving AI or
server-owned data goes through the backend, which takes the user's identity
only from their verified Firebase ID token. Vercel Cron calls `/api/tick`
daily to run reflections; the app also catches up a missed one when it opens.

## Project structure

```
lib/
  main.dart, app.dart     start-up, theme, session handling
  core/                   theme, routing, backend client, validators, utils
  data/                   models, repositories, Firebase and local storage
  features/
    home/ journal/ mood_tracking/ ai_companion/ profile/ settings/
    authentication/ onboarding/ splash/ shell/   (tabs and navigation)
  shared/                 reusable widgets, layouts and illustrations
test/                     widget and unit tests
functions/
  src/                    backend: alex/, memory/, analysis/, quotes/,
                          account/, server/ (Express app), lib/
  api/index.js            Vercel entry point
  scripts/                emulator and safety test scripts
  FREE-HOSTING.md         backend hosting guide (Vercel, free tiers)
docs/data-protection.md   data flows, privacy controls and known limits
firestore.rules           database security rules
```

## Getting started

### Prerequisites

- Flutter 3.47 or newer (Dart 3.13+) and the Android SDK
- Node.js 22 and npm (backend)
- Firebase CLI (`npm install -g firebase-tools`) for the emulators and
  deploying rules

### 1. Install

```
git clone <repo-url> solace
cd solace
flutter pub get
cd functions && npm install && cd ..
```

### 2. Firebase

The app is set up for the Firebase project in `firebase.json`
(`lib/firebase_options.dart` and `android/app/google-services.json`). To use
your own project instead, enable Email/Password sign-in and Firestore, then
run `flutterfire configure`. Deploy the rules and indexes once:

```
firebase deploy --only firestore
```

### 3. Backend keys

The backend needs these environment variables. Never put them in the app or
commit them.

| Variable | Used for |
| --- | --- |
| `GROQ_ALEX_API_KEY` | Alex's replies and memories |
| `GROQ_ANALYSIS_API_KEY` | Nightly reflections |
| `API_NINJAS_API_KEY` | Daily quote |
| `CRON_SECRET` | Protects `/api/tick` |
| `FIREBASE_SERVICE_ACCOUNT` | Server access to the real Firestore (not needed with the emulators) |
| `GROQ_ALEX_MODEL`, `GROQ_ANALYSIS_MODEL` | Optional model overrides |

For production, add them to Vercel; see
[functions/FREE-HOSTING.md](functions/FREE-HOSTING.md) for the full setup,
including a least-privilege service account. For local development against
the emulators, the Groq, API Ninjas and model settings can go in a `.env`
file at the project root (git-ignored); `CRON_SECRET` is read from the
environment only.

### 4. Run

Against your deployed backend:

```
flutter run --dart-define=API_BASE_URL=https://<your-app>.vercel.app
```

Fully local, with the Firebase emulators and the local server:

```
firebase emulators:start --only auth,firestore
cd functions && npm run server:emulators
flutter run --dart-define=USE_FIREBASE_EMULATORS=true --dart-define=API_BASE_URL=http://10.0.2.2:8787
```

Without `API_BASE_URL`, the app calls Firebase Cloud Functions instead, which
needs the paid Blaze plan and `npm run deploy` in `functions/`.

## Testing

```
flutter analyze
flutter test
```

Backend (from `functions/`):

| Command | What it checks |
| --- | --- |
| `npm test` | Unit tests: limits, prompts, schemas, log safety |
| `npm run test:isolation` | Users can't reach each other's data, through the rules or the API (starts the emulators itself, no AI calls) |
| `npm run build && node scripts/alex-guardrails.mjs` | Alex's safety behaviour against the real model (makes paid Groq calls) |
| `node scripts/emulator-e2e.mjs` | End-to-end run with the emulators already running (real AI calls; see the script's header) |
| `npm run build && cd .. && firebase emulators:exec --only firestore "node functions/scripts/reflection-check.mjs"` | The Daily Reflection end to end: right day's data, second person, honest on thin days, crisis guidance, no overwrites, scheduling (real AI calls) |
| `node scripts/seed-mood-calendar.mjs` | Seeds the running emulators with a test account for the Mood calendar |

## Building

Release APK pointing at the deployed backend:

```
flutter build apk --release --dart-define=API_BASE_URL=https://<your-app>.vercel.app
```

The APK is written to `build/app/outputs/flutter-apk/app-release.apk`.

- **Version**: set `version:` in `pubspec.yaml` (`1.0.0+2` means version
  1.0.0, build 2). Raise the build number for each release you share.
- **Signing**: release builds are currently signed with the debug key, which
  is fine for installing on your own devices. Set up a release keystore
  before publishing to the Play Store.
- **Launch screen**: generated by `flutter_native_splash` from `pubspec.yaml`.
  After changing it, run `dart run flutter_native_splash:create`.
- **App icon**: generated by `flutter_launcher_icons`; run
  `dart run flutter_launcher_icons` after changing it.

## Deploying the backend

Push to the branch Vercel deploys from (the Vercel project's root directory is
`functions`). Check `https://<your-app>.vercel.app/api/health` returns
`{"ok":true}`. Firestore rules deploy separately with
`firebase deploy --only firestore`.

## Privacy and safety

- Firestore rules let each user read only their own data; the backend checks
  identity on every call and rate-limits messages to Alex.
- Logs never include journal, chat or memory text.
- Alex identifies as an AI, doesn't diagnose, encourages real-world support,
  and shows crisis resources when a message may signal danger.
- Text sent to the AI service can't be recalled; exports are unencrypted.

Full details and known limitations are in
[docs/data-protection.md](docs/data-protection.md).

## Platform support

Android only for now. The project has no `ios/` folder yet; the Flutter code
is cross-platform, so adding iOS means running
`flutter create --platforms=ios .`, adding the iOS Firebase app, and
regenerating the launch screen.

## License

No license has been chosen yet. Add one before sharing the code publicly.
