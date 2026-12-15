# Running the backend without Blaze

Firebase stays on the free **Spark** plan, which still covers Auth and
Firestore. The backend code in `src/` runs as a normal Express server on
**Vercel** (free Hobby plan). Vercel Cron, the app itself and (best effort)
GitHub Actions replace Cloud Scheduler.

| Cloud Functions piece | Replacement |
|---|---|
| Callables (`sendAlexMessage`, `getDailyQuote`, ...) | `POST /api/<name>`, using the same callable protocol |
| Secret Manager | Vercel environment variables |
| `onAlexReplyCreated` trigger | The server runs memory extraction, the summary and the title itself after each reply (`waitUntil`) |
| `onUserProfileWritten` trigger | Each user's analysis schedule is synced when they call the API |
| `runDailyAnalyses` schedule | `/api/tick`, called daily by **Vercel Cron** (`vercel.json`) and hourly, best effort, by `.github/workflows/analysis-tick.yml`; plus the app calls `syncMyAnalysis` when it opens, which catches up an overdue analysis for that user |

The Cloud Functions exports still work, so you can move to Blaze later
with no code changes.

## 1. Firebase service account (least privilege)

The server only reads and writes Firestore. Verifying ID tokens needs no
IAM role. So use a dedicated account rather than the all-powerful default
"firebase-adminsdk" one:

1. Google Cloud Console (same project, no billing needed) → IAM & Admin →
   **Service accounts** → *Create service account*, e.g. `solace-backend`.
2. Grant it only **Cloud Datastore User** (`roles/datastore.user`).
3. Open it → **Keys** → *Add key* → JSON. Keep the file private. It is
   git-ignored by name pattern, but store it outside the repo anyway.

Use a separate key (and separate Groq keys) for development, and delete any
key you no longer use.

## 2. Deploy to Vercel

1. Push the repo to GitHub. Go to https://vercel.com → *Add New Project* →
   import the repo.
2. Set **Root Directory** to `functions`. `vercel.json` handles the
   build settings.
3. Add these **Environment Variables**:
   - `FIREBASE_SERVICE_ACCOUNT`: the whole JSON key file, pasted as one value
   - `GROQ_ALEX_API_KEY`, `GROQ_ANALYSIS_API_KEY`, `API_NINJAS_API_KEY`
   - `CRON_SECRET`: any long random string
   - Optional: `GROQ_ALEX_MODEL`, `GROQ_ANALYSIS_MODEL`
4. Deploy. Check `https://<your-app>.vercel.app/api/health`. It should
   return `{"ok":true}`.

Deploy the Firestore rules and indexes once. This works on Spark:

```
firebase deploy --only firestore
```

## 3. Scheduler

Daily analyses don't depend on any single scheduler. Any of these is enough,
and they are safe to overlap (each day is analysed once):

1. **Vercel Cron** (`crons` in `vercel.json`): calls `GET /api/tick` once a
   day at 17:xx UTC (01:00-01:59 in UTC+8). Hobby allows one run per day and
   fires somewhere within the hour. Vercel sends `CRON_SECRET` as the Bearer
   token automatically. Nothing to set up beyond `CRON_SECRET`.
2. **The app**: on sign-in, on resume, and when a past day's reflection is
   missing, it calls `syncMyAnalysis`, which runs that user's overdue
   analysis (and catches up to 7 missed days).
3. **GitHub Actions** (hourly, best effort). GitHub's free scheduler can be
   delayed or skip runs entirely (it ran once in its first ~30 hours here),
   so it is only a backup. A run fails (red) if its secrets are missing.

An analysis always covers the local day that ended before the user's due
time, so a late run still analyses the right day.

For the GitHub backup, open Settings → Secrets and variables → Actions in
the repo and add:

- `SOLACE_API_URL`: `https://<your-app>.vercel.app` (no trailing slash)
- `CRON_SECRET`: the same value you set on Vercel

You can start a run by hand from the **Actions** tab (*Daily analysis tick* →
*Run workflow*).

## 4. Point the app at it

```
flutter run --dart-define=API_BASE_URL=https://<your-app>.vercel.app
```

Without `API_BASE_URL`, the app calls Cloud Functions, or the Functions
emulator when `USE_FIREBASE_EMULATORS=true`.

## Local testing

Start the Auth and Firestore emulators, then run:

```
npm run server:emulators      # http://localhost:8787/api, keys from the root .env
flutter run --dart-define=USE_FIREBASE_EMULATORS=true --dart-define=API_BASE_URL=http://10.0.2.2:8787
```

To check that users can't reach each other's data (rules and API), run
`npm run test:isolation`. It starts the emulators itself and makes no AI
calls. See `../docs/data-protection.md`.

To trigger the analysis by hand:
`curl -X POST -H "Authorization: Bearer $CRON_SECRET" http://localhost:8787/api/tick`
(set `CRON_SECRET` in the environment first).

## Limits to know

- **Vercel Hobby** (no card): functions may run up to 300 s (set in
  `vercel.json`); work started with `waitUntil` shares that limit. Fluid
  compute (default for new projects) includes 1M invocations and 4 h of
  active CPU per month; waiting on Groq/Firestore doesn't count as CPU.
  Hobby never bills: over the limit, functions pause until the 30-day
  window resets. Hobby is for non-commercial use.
- **Ticks**: each tick analyses users in batches of 5 and starts no new
  batch after 180 s. Anyone left over is handled by the next tick.
- **GitHub Actions** cron runs hourly at minute 17 but can start late or be
  skipped entirely (best effort; see section 3). Each run bills at least a minute: hourly is ~720 of the ~2,000 free
  minutes/month on a private repo (every 15 min would exceed it). Public
  repos: minutes are free, but schedules turn off after 60 days of no
  repo activity. Alternative: a free cron-job.org job calling the same URL
  with the same `Authorization` header.
- **Groq**: check your account's limits at console.groq.com. On 2026-12-15
  this one allowed only **100 requests a day** for `openai/gpt-oss-120b`,
  shared by every key in the organization: all users, the nightly
  reflections and local test scripts. A chat message uses one request, plus
  one for a new conversation's title and one about every 4 messages for
  memory. When it runs out, Alex can't reply until it refills.
- **Spark Firestore**: 50k reads, 20k writes, 20k deletes per day.
- **Alex message limits** (per user, both hosts): 8 messages a minute and
  200 a day (`limits` in `src/config.ts`). Messages that may signal a crisis
  skip the per-minute limit and get 25 extra a day. Other endpoints have no
  per-user rate limit.
