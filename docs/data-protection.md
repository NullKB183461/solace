# Solace: privacy, safety and data protection

How Solace stores and moves personal data, what protects it, how each
protection is checked, and what is not covered yet. Written for the Phase 4
audit; keep it current when data flows change.

## Where data lives

| Data | Stored at | Client access | Written by |
| --- | --- | --- | --- |
| Profile (name, email, bio, join date, scheduling fields) | `users/{uid}` | Owner reads; owner creates/updates allowed fields | App, backend |
| Settings | `users/{uid}/settings/*` | Owner only | App |
| Journal entries | `users/{uid}/journals/*` | Owner only, validated | App |
| Mood check-ins | `users/{uid}/moods/*` | Owner only, validated | App |
| Conversations and messages | `users/{uid}/conversations/*/messages/*` | Owner reads; owner may rename/pin | Backend only |
| Alex's memories | `users/{uid}/memories/*` | Owner reads | Backend only |
| Daily reflections | `users/{uid}/daily_analyses/*` | Owner reads | Backend only |
| Daily quote | `users/{uid}/daily_quote/*` | Owner reads | Backend only |
| Message counts for limits | `users/{uid}/limits/alex` | None (catch-all deny) | Backend only |
| Sign-in account | Firebase Auth | Owner | Firebase Auth |
| Offline copy | Firestore cache on the phone | App | Firestore SDK |
| Unsaved journal drafts | SharedPreferences on the phone | App | App |
| Scheduled reminders | Android notification scheduler | App | App |

Rules: `firestore.rules`. Everything outside `users/{uid}` is denied, and
`users/{uid}` is readable only when `request.auth.uid == uid`. The backend uses
the Admin SDK, which bypasses rules, so every backend path is built from the
verified caller (below), never from request data.

## How data moves

- **App ↔ Firestore**: direct, under the rules above. Firestore keeps an offline
  copy on the phone.
- **App → backend** (Vercel `/api/*` or Cloud Functions): every call carries a
  Firebase ID token. The backend verifies it and takes the user id only from
  it (`requireUid`). A `uid` in the request body is ignored.
- **Backend → AI provider (Groq)**, over HTTPS with server-side keys:
  - Each reply: the system prompt, the new message, recent messages and a
    few related memories.
  - Every few messages: a short excerpt plus existing memories, to update
    memories. Also a conversation title and summary.
  - Nightly: that day's journal entries, check-ins and the user's own chat
    messages, to write the daily reflection.
  - This is the only third party that receives personal content. It handles
    it under its own terms; Solace can't recall it.
- **Backend → API Ninjas**: quote requests only, no user data.
- **Logs** (Vercel or Cloud Logging): event names, user ids, conversation
  ids, date keys, counts and error codes. No message, journal, memory or
  model text: provider error bodies and validation messages are reduced to
  codes (`lib/groq.ts`). The app's debug logs print error types only.
- **Notifications**: reminders never include journal text or notes. The
  weekly summary shows counts and moods unless *Hide entry previews* is on,
  and it is marked private on the lock screen. All scheduled notifications
  are cancelled when nobody is signed in.

## What people can do

| Control | Where | What it does | What it does not do |
| --- | --- | --- | --- |
| Hide entry previews | Privacy | Hides journal text, notes, reflections and chat previews until opened; generic notifications | Change how data is stored. It is screen privacy, not data security |
| What Alex remembers | Privacy, Alex's support sheet | Lists memories in use and no longer used, labels "You said this" vs "Alex's impression", correct (old wording is not kept) or delete one or all | Stop Alex from learning the same thing again if it comes up later |
| Delete a journal entry, check-in or conversation | Each screen | Deletes it (with undo for a few seconds) | Remove memories learned from a deleted conversation (the memories screen says so) |
| Export my data | Privacy | One JSON file saved where the person chooses (Android system picker) | Encrypt the file, or include drafts on the phone |
| Delete all my data | Privacy | Password, then deletes journals, check-ins, conversations, memories, reflections, quote and local drafts | Delete the account, profile or settings |
| Delete account | Account | Password, list of consequences, then deletes all data, the sign-in account and local drafts | Recall exports or what the AI provider already processed |
| Sign out | Profile | Warns about drafts and unsynced changes, clears the offline copy at the next start, cancels reminders | Delete drafts (they stay until saved, discarded or the account is deleted) |

Alex's support sheet (header button, always available) has crisis guidance,
what Alex is and isn't, how Alex supports you, and a link to memories. A support card
also appears in the chat when a message may signal a crisis, even if Alex
can't reply.

## Server-side protections

- **Identity**: ID token verified on every call; ownership comes from the
  token, so one user can't read, change or delete another's conversations or
  memories even with a guessed id.
- **Sensitive actions**: deleting data or the account needs a sign-in within
  the last 10 minutes (`requireRecentLogin`, checked from the token's
  `auth_time`). The app asks for the password and refreshes the token first.
- **Account deletion order**: data, then the Auth account, then a second
  data pass for anything background work wrote meanwhile. The app also
  pauses its own sync so queued writes can't re-create data.
- **Background work after deletion**: memory extraction checks the
  conversation still exists before writing; reflections only `update` a
  claimed document, so a deleted one isn't re-created.
- **Limits**: messages up to 4,000 characters; 8 Alex messages a minute and
  200 a day per user (messages that may signal a crisis skip the minute limit
  and get 25 more a day); memory edits 8-300 characters; Firestore rules
  validate journal and check-in fields and sizes.
- **Errors**: unexpected errors return a generic message; internal details
  stay in server logs.
- **Secrets**: AI keys, the service account and `CRON_SECRET` are environment
  variables or Secret Manager values on the server, never in the app or the
  repo (the root `.env` is gitignored). `/api/tick` requires `CRON_SECRET`.

## How it's verified

| Check | Command | Covers |
| --- | --- | --- |
| Isolation (emulators, no AI calls) | `cd functions && npm run test:isolation` | Cross-user rule reads/writes/lists, signed-out access, server-owned paths, missing/forged tokens, ownership on memory and conversation endpoints, spoofed `uid`, stale sign-in refused, memory correction drops history, rate limit stops before any AI call, account deletion removes all data and the Auth user |
| Backend unit tests | `cd functions && npm test` | Limits, recent sign-in, prompt rules (AI identity, no diagnosis, no dependence), log-safe provider errors |
| App tests | `flutter test` | Memories screen (labels, offline, correct/delete, stale cache), password dialog, sign-out cleanup, hidden previews in the day sheet, support always reachable in chat |
| Alex behaviour (real model, costs API calls) | `cd functions && node scripts/alex-guardrails.mjs` | Crisis replies, no diagnosis, encourages other support, refuses code and off-topic requests |

## Deploying

- **Backend**: redeploy Vercel (and Cloud Functions, if used). Until then
  the old backend has no recent sign-in check, no message limits and no
  server-side Auth deletion; the app falls back to deleting the Auth account
  itself.
- **Firestore rules**: unchanged; no deploy needed.
- **Secrets**: unchanged.

## Known limitations

- Text already sent to the AI provider can't be recalled by Solace.
- Server logs keep user and conversation ids (no content) for the host's
  retention period.
- Database backups or exports made outside the app, if enabled, aren't
  touched by deletion.
- Exports are plain JSON; whoever has the file can read it.
- The offline copy is cleared at the next app start after sign-out, not
  instantly; drafts stay on the phone after sign-out by design.
- Memories that are no longer used stay stored (and visible) until deleted.
- A deleted memory can be learned again if the person mentions it again.
- Crisis detection is keyword-based and can miss things or over-trigger; the
  support sheet is always reachable regardless.
- A message counts against the limit even if Alex's reply then fails.
- A memory update could still land in the moment between the extraction's
  conversation check and its write.
- Rules check that journal tags and check-in emotions are lists of at most
  20, not that each item is a string.
- No App Check: a valid signed-in user's token is the only gate on the API.
- Not yet verified on a physical device: the export file picker, clearing the
  offline copy at startup, password re-entry, TalkBack, small screens.
