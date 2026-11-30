/**
 * Hourly scheduler. Each user has `analysisNextDueAt` (00:30 in their local
 * time). When it passes, the previous local day is analysed once, then the
 * next due time is set. Failed runs retry hourly up to the attempt limit.
 * Nothing here is triggered by opening the app.
 */
import { onSchedule } from "firebase-functions/v2/scheduler";
import { onDocumentWritten } from "firebase-functions/v2/firestore";
import { logger } from "firebase-functions";
import { db, paths, Timestamp } from "../lib/firestore";
import { clampOffset, nextLocalTime, previousLocalDateKey } from "../lib/time";
import { GROQ_ANALYSIS_API_KEY, limits, models, REGION, secretValue } from "../config";
import { runDailyAnalysis, type RunOutcome } from "./runner";

export function nextDueAt(now: Date, offset: number): Date {
  return nextLocalTime(now, offset, limits.analysisLocalHour, limits.analysisLocalMinute);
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
    const uid = user.id;
    const offset = clampOffset(user.get("utcOffsetMinutes"));
    const dateKey = previousLocalDateKey(now, offset);
    let outcome: RunOutcome;
    try {
      outcome = await runDailyAnalysis({ uid, dateKey, offsetMinutes: offset, apiKey, model: models.analysis, now });
    } catch (err) {
      logger.error("daily_analysis_unexpected", { uid, dateKey, error: String(err) });
      outcome = { status: "failed", attempts: 0, reason: "unexpected" };
    }
    outcomes.push(outcome);

    const retry =
      outcome.status === "failed" && outcome.attempts < limits.analysisMaxAttempts;
    // Another run holds the lease (a concurrent tick, or one cut off by a
    // host timeout before it could finish). Check back after the lease, so
    // the day is not lost; if the other run completed, that check skips.
    const leased = outcome.status === "skipped" && outcome.reason === "in_progress";
    const next = retry
      ? new Date(now.getTime() + 60 * 60 * 1000)
      : leased
        ? new Date(now.getTime() + 30 * 60 * 1000)
        : nextDueAt(now, offset);
    await user.ref.update({
      analysisNextDueAt: Timestamp.fromDate(next),
      analysisOffsetMinutes: offset,
      lastAnalysisDate: dateKey,
      lastAnalysisStatus: outcome.status,
    });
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
