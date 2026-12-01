/**
 * Daily-analysis scheduling. Each user has `analysisNextDueAt` (00:30 in
 * their local time). Once it passes, the local day that ended before it is
 * analysed once, then the next due time is set.
 *
 * Triggers (any of them is enough; all are safe to overlap):
 *  - a scheduler calling processDueUsers (Cloud Scheduler, Vercel Cron,
 *    GitHub Actions), and
 *  - the app, through `syncMyAnalysis`, so a missed or late scheduler run
 *    is caught up the next time the user opens the app.
 *
 * The analysed day comes from the due time, not from when the run happens,
 * so a late run still analyses the right day and missed days are caught up
 * (at most MAX_CATCH_UP_DAYS back). runDailyAnalysis is idempotent per day.
 */
import { onSchedule } from "firebase-functions/v2/scheduler";
import { onDocumentWritten } from "firebase-functions/v2/firestore";
import { HttpsError, onCall, type CallableRequest } from "firebase-functions/v2/https";
import { logger } from "firebase-functions";
import { db, paths, Timestamp, toDate } from "../lib/firestore";
import { requireUid } from "../lib/auth";
import { runInBackground } from "../lib/background";
import { clampOffset, nextLocalTime, previousLocalDateKey } from "../lib/time";
import { GROQ_ANALYSIS_API_KEY, limits, models, REGION, secretValue } from "../config";
import { runDailyAnalysis, type RunOutcome } from "./runner";

const HOUR = 60 * 60 * 1000;
const DAY = 24 * HOUR;
const MAX_CATCH_UP_DAYS = 7;

export function nextDueAt(now: Date, offset: number): Date {
  return nextLocalTime(now, offset, limits.analysisLocalHour, limits.analysisLocalMinute);
}

export interface DayOutcome extends RunOutcome {
  dateKey: string;
}

/**
 * Runs every analysis this user is due for, oldest first, and moves their
 * schedule forward after each day (so a run cut off by a host timeout keeps
 * its progress). Stops early on a failure that should be retried later.
 */
export async function processUser(
  user: FirebaseFirestore.DocumentSnapshot,
  now: Date,
  apiKey: string,
): Promise<DayOutcome[]> {
  const uid = user.id;
  const offset = clampOffset(user.get("utcOffsetMinutes"));
  const dueAt = toDate(user.get("analysisNextDueAt"));
  if (!dueAt || dueAt.getTime() > now.getTime()) return [];

  // Don't backfill weeks of history after a long outage.
  let anchor = new Date(Math.max(dueAt.getTime(), now.getTime() - MAX_CATCH_UP_DAYS * DAY));
  const outcomes: DayOutcome[] = [];

  for (let i = 0; i < MAX_CATCH_UP_DAYS + 1; i++) {
    // The local day that ended before the due time. anchor <= now, so this
    // day is always over.
    const dateKey = previousLocalDateKey(anchor, offset);
    let outcome: RunOutcome;
    try {
      outcome = await runDailyAnalysis({ uid, dateKey, offsetMinutes: offset, apiKey, model: models.analysis, now });
    } catch (err) {
      logger.error("daily_analysis_unexpected", { uid, dateKey, error: String(err) });
      outcome = { status: "failed", attempts: 0, reason: "unexpected" };
    }
    outcomes.push({ ...outcome, dateKey });

    const retry = outcome.status === "failed" && outcome.attempts < limits.analysisMaxAttempts;
    // Another run holds the lease (a concurrent trigger, or one cut off by a
    // host timeout). Check back after the lease expires; if the other run
    // completed by then, that check just skips.
    const leased = outcome.status === "skipped" && outcome.reason === "in_progress";
    const next = retry
      ? new Date(now.getTime() + HOUR)
      : leased
        ? new Date(now.getTime() + 30 * 60 * 1000)
        : nextDueAt(anchor, offset);
    await user.ref.update({
      analysisNextDueAt: Timestamp.fromDate(next),
      analysisOffsetMinutes: offset,
      lastAnalysisDate: dateKey,
      lastAnalysisStatus: outcome.status,
      lastAnalysisRunAt: Timestamp.fromDate(new Date()),
    });

    if (retry || leased || next.getTime() > now.getTime()) break;
    anchor = next; // still behind: catch up the next missed day
  }
  return outcomes;
}

export async function processDueUsers(
  now: Date,
  batchSize: number = limits.analysisBatchSize,
): Promise<{ processed: number; outcomes: RunOutcome[] }> {
  const due = await db
    .collection("users")
    .where("analysisNextDueAt", "<=", Timestamp.fromDate(now))
    .orderBy("analysisNextDueAt")
    .limit(batchSize)
    .get();

  const apiKey = secretValue(GROQ_ANALYSIS_API_KEY);
  const outcomes: RunOutcome[] = [];
  for (const user of due.docs) {
    outcomes.push(...(await processUser(user, now, apiKey)));
  }
  return { processed: due.size, outcomes };
}

export const runDailyAnalyses = onSchedule(
  {
    schedule: "every 60 minutes",
    timeZone: "Etc/UTC",
    region: REGION,
    secrets: [GROQ_ANALYSIS_API_KEY],
    timeoutSeconds: 540,
    memory: "512MiB",
    retryCount: 0,
  },
  async () => {
    const result = await processDueUsers(new Date());
    logger.info("daily_analyses_tick", {
      processed: result.processed,
      statuses: result.outcomes.map((o) => o.status),
    });
  },
);

/**
 * Keeps each user's analysis schedule in sync with their timezone. These
 * fields are server-owned (security rules block client writes).
 */
export const onUserProfileWritten = onDocumentWritten(
  { document: "users/{uid}", region: REGION },
  async (event) => {
    const after = event.data?.after;
    if (!after?.exists) return;
    await syncAnalysisSchedule(event.params.uid, after);
  },
);

/** Sets or refreshes a user's next analysis time from their timezone. */
export async function syncAnalysisSchedule(
  uid: string,
  profile?: FirebaseFirestore.DocumentSnapshot,
): Promise<void> {
  const snap = profile ?? (await paths.user(uid).get());
  if (!snap.exists) return;
  const offset = clampOffset(snap.get("utcOffsetMinutes"));
  const hasDue = snap.get("analysisNextDueAt") instanceof Timestamp;
  if (hasDue && snap.get("analysisOffsetMinutes") === offset) return;
  await paths.user(uid).update({
    analysisNextDueAt: Timestamp.fromDate(nextDueAt(new Date(), offset)),
    analysisOffsetMinutes: offset,
  });
}

/**
 * Called by the app when it opens (and when a past day's reflection is
 * missing). Syncs the caller's schedule and, if their analysis is overdue
 * because a scheduler run was missed, runs it. On hosts that support it the
 * work continues after the response; the app re-reads the result later.
 */
export async function syncMyAnalysisHandler(request: CallableRequest<unknown>) {
  const uid = requireUid(request);
  await syncAnalysisSchedule(uid);
  const user = await paths.user(uid).get();
  if (!user.exists) return { due: false };
  const now = new Date();
  const dueAt = toDate(user.get("analysisNextDueAt"));
  if (!dueAt || dueAt.getTime() > now.getTime()) {
    return { due: false, nextDueAt: dueAt?.toISOString() ?? null };
  }
  let apiKey: string;
  try {
    apiKey = secretValue(GROQ_ANALYSIS_API_KEY);
  } catch (err) {
    logger.error("sync_my_analysis_config", { error: String(err) });
    throw new HttpsError("internal", "Something went wrong. Please try again.");
  }
  await runInBackground(async () => {
    const outcomes = await processUser(user, now, apiKey);
    logger.info("sync_my_analysis_done", { uid, outcomes: outcomes.map((o) => `${o.dateKey}:${o.status}`) });
  });
  return { due: true };
}

export const syncMyAnalysis = onCall(
  { region: REGION, secrets: [GROQ_ANALYSIS_API_KEY], timeoutSeconds: 300 },
  syncMyAnalysisHandler,
);
