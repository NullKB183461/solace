/**
 * Per-user limit on messages to Alex, so one account can't exhaust the AI
 * quota (or run up cost) for everyone. State lives in
 * users/{uid}/limits/alex: server-only (no client rule matches it) and
 * removed with the rest of the user's data.
 */
import { HttpsError } from "firebase-functions/v2/https";
import { db, paths } from "./firestore";
import { limits } from "../config";

export interface QuotaState {
  /** Start of the current one-minute window (ms since epoch). */
  minuteStart: number;
  minuteCount: number;
  /** UTC date of the daily window, YYYY-MM-DD. */
  day: string;
  dayCount: number;
}

export interface QuotaLimits {
  perMinute: number;
  perDay: number;
  /**
   * Messages that may signal a crisis skip the per-minute limit and get a
   * little extra daily room: someone in distress must not be told to wait.
   */
  urgent: boolean;
}

/** Extra daily messages allowed for urgent messages. */
const URGENT_DAILY_ALLOWANCE = 25;

export type QuotaDecision =
  | { ok: true; next: QuotaState }
  | { ok: false; reason: "minute" | "day" };

/** Pure decision: whether one more message fits, and the state after it. */
export function checkQuota(
  state: Partial<QuotaState> | undefined,
  nowMs: number,
  opts: QuotaLimits,
): QuotaDecision {
  const day = new Date(nowMs).toISOString().slice(0, 10);
  const start = typeof state?.minuteStart === "number" ? state.minuteStart : null;
  const sameMinute = start !== null && nowMs >= start && nowMs - start < 60_000;
  const minuteStart = sameMinute ? start : nowMs;
  const minuteCount = sameMinute ? Number(state?.minuteCount ?? 0) : 0;
  const dayCount = state?.day === day ? Number(state?.dayCount ?? 0) : 0;

  const dayLimit = opts.perDay + (opts.urgent ? URGENT_DAILY_ALLOWANCE : 0);
  if (dayCount >= dayLimit) return { ok: false, reason: "day" };
  if (!opts.urgent && minuteCount >= opts.perMinute) return { ok: false, reason: "minute" };
  return {
    ok: true,
    next: { minuteStart, minuteCount: minuteCount + 1, day, dayCount: dayCount + 1 },
  };
}

/** Counts one message to Alex, or throws resource-exhausted if over the limit. */
export async function consumeAlexQuota(uid: string, urgent: boolean, nowMs = Date.now()): Promise<void> {
  const ref = paths.user(uid).collection("limits").doc("alex");
  const decision = await db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    const result = checkQuota(snap.data() as Partial<QuotaState> | undefined, nowMs, {
      perMinute: limits.alexMessagesPerMinute,
      perDay: limits.alexMessagesPerDay,
      urgent,
    });
    if (result.ok) tx.set(ref, result.next);
    return result;
  });
  if (decision.ok) return;
  throw new HttpsError(
    "resource-exhausted",
    decision.reason === "day"
      ? "You've reached today's limit for messages to Alex. It resets tomorrow."
      : "That's a lot of messages in a short time. Please wait a minute and try again.",
    { reason: `rate_limit_${decision.reason}` },
  );
}
