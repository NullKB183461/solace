/**
 * Runs one user's daily emotional analysis for one local calendar day.
 * Idempotent: the document id is the date, and a transactional claim with
 * status + lease prevents duplicate processing and duplicate LLM calls.
 */
import { logger } from "firebase-functions";
import { db, paths, Timestamp, toDate } from "../lib/firestore";
import { completeJson, LlmError } from "../lib/groq";
import { clip } from "../lib/text";
import { localDayRange } from "../lib/time";
import { limits } from "../config";
import { ANALYSIS_SYSTEM_PROMPT } from "./prompts";
import { ANALYSIS_SCHEMA_VERSION, DailyAnalysisSchema, type AnalysisStatus } from "./schema";

const LOCK_MS = 6 * 60 * 1000;
const MAX_JOURNAL_CHARS = 4000;
const MAX_TOTAL_CHARS = 24000;

export interface RunOutcome {
  status: AnalysisStatus | "skipped";
  attempts: number;
  reason?: string;
}

interface Payload {
  date: string;
  journalEntries: { time: string; title: string; category: string; mood: string | null; tags: string[]; text: string }[];
  moodCheckIns: { time: string; mood: string; score: number | null; emotions: string[]; note: string }[];
  conversationMessages: { conversation: string; time: string; text: string }[];
  previousDays: { date: string; overview: string; keywords: string[] }[];
}

const MOOD_SCORES: Record<string, number> = { joyful: 5, calm: 4, okay: 3, low: 2, stressed: 1 };

function hhmm(d: Date | null, offsetMinutes: number): string {
  if (!d) return "";
  const local = new Date(d.getTime() + offsetMinutes * 60000);
  return local.toISOString().slice(11, 16);
}

export async function collectDayData(
  uid: string,
  dateKey: string,
  offsetMinutes: number,
): Promise<Payload> {
  const { start, end } = localDayRange(dateKey, offsetMinutes);
  const [journals, moods, conversations] = await Promise.all([
    paths.journals(uid).where("createdAt", ">=", start).where("createdAt", "<", end).orderBy("createdAt").limit(30).get(),
    paths.moods(uid).where("date", ">=", start).where("date", "<", end).orderBy("date").limit(20).get(),
    paths.conversations(uid).where("updatedAt", ">=", start).limit(20).get(),
  ]);

  let budget = MAX_TOTAL_CHARS;
  const take = (text: string, max: number) => {
    const out = clip(text, Math.min(max, Math.max(0, budget)));
    budget -= out.length;
    return out;
  };

  const journalEntries = journals.docs.map((d) => {
    const j = d.data();
    return {
      time: hhmm(toDate(j.createdAt), offsetMinutes),
      title: clip(String(j.title ?? ""), 120),
      category: String(j.category ?? ""),
      mood: j.mood ? String(j.mood) : null,
      tags: Array.isArray(j.tags) ? j.tags.slice(0, 8).map(String) : [],
      text: take(String(j.content ?? ""), MAX_JOURNAL_CHARS),
    };
  });

  const moodCheckIns = moods.docs.map((d) => {
    const m = d.data();
    const mood = String(m.mood ?? "");
    return {
      time: hhmm(toDate(m.date), offsetMinutes),
      mood,
      score: MOOD_SCORES[mood] ?? null,
      emotions: Array.isArray(m.emotions) ? m.emotions.slice(0, 8).map(String) : [],
      note: take(String(m.note ?? ""), 600),
    };
  });

  // Only the user's own words from conversations within the day.
  const conversationMessages: Payload["conversationMessages"] = [];
  for (const c of conversations.docs) {
    if (budget <= 0) break;
    const msgs = await c.ref
      .collection("messages")
      .where("createdAt", ">=", start)
      .where("createdAt", "<", end)
      .orderBy("createdAt")
      .limit(60)
      .get();
    for (const m of msgs.docs) {
      if (m.get("role") !== "user") continue;
      conversationMessages.push({
        conversation: clip(String(c.get("title") ?? "Conversation"), 60),
        time: hhmm(toDate(m.get("createdAt")), offsetMinutes),
        text: take(String(m.get("content") ?? ""), 1200),
      });
    }
  }

  return { date: dateKey, journalEntries, moodCheckIns, conversationMessages, previousDays: [] };
}

/** Short summaries of up to 3 earlier completed days, for comparison only. */
async function previousDays(uid: string, dateKey: string): Promise<Payload["previousDays"]> {
  const snap = await paths
    .dailyAnalyses(uid)
    .where("status", "==", "completed")
    .where("date", "<", dateKey)
    .orderBy("date", "desc")
    .limit(3)
    .get();
  return snap.docs.map((d) => ({
    date: String(d.get("date")),
    overview: clip(String(d.get("analysis.overview") ?? ""), 400),
    keywords: (d.get("analysis.keywords") as string[] | undefined)?.slice(0, 8) ?? [],
  }));
}

export async function runDailyAnalysis(args: {
  uid: string;
  dateKey: string;
  offsetMinutes: number;
  apiKey: string;
  model: string;
  now?: Date;
}): Promise<RunOutcome> {
  const { uid, dateKey, offsetMinutes } = args;
  const now = args.now ?? new Date();
  const ref = paths.dailyAnalyses(uid).doc(dateKey);
  const { start, end } = localDayRange(dateKey, offsetMinutes);

  // Claim the work.
  const claim = await db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    const d = snap.data() ?? {};
    const status = d.status as AnalysisStatus | undefined;
    const attempts = Number(d.attempts ?? 0);
    if (status === "completed" || status === "no_activity") {
      return { ok: false as const, outcome: { status: "skipped" as const, attempts, reason: `already_${status}` } };
    }
    if (status === "processing" && toDate(d.lockedUntil) && toDate(d.lockedUntil)!.getTime() > now.getTime()) {
      return { ok: false as const, outcome: { status: "skipped" as const, attempts, reason: "in_progress" } };
    }
    if (status === "failed" && attempts >= limits.analysisMaxAttempts) {
      return { ok: false as const, outcome: { status: "failed" as const, attempts, reason: "max_attempts" } };
    }
    tx.set(
      ref,
      {
        date: dateKey,
        periodStart: Timestamp.fromDate(start),
        periodEnd: Timestamp.fromDate(end),
        utcOffsetMinutes: offsetMinutes,
        status: "processing",
        attempts: attempts + 1,
        lockedUntil: Timestamp.fromMillis(now.getTime() + LOCK_MS),
        createdAt: d.createdAt ?? Timestamp.fromDate(now),
        updatedAt: Timestamp.fromDate(now),
        schemaVersion: ANALYSIS_SCHEMA_VERSION,
      },
      { merge: true },
    );
    return { ok: true as const, attempts: attempts + 1 };
  });
  if (!claim.ok) return claim.outcome;

  try {
    const payload = await collectDayData(uid, dateKey, offsetMinutes);
    const sourceCounts = {
      journalEntries: payload.journalEntries.length,
      moodCheckIns: payload.moodCheckIns.length,
      conversationMessages: payload.conversationMessages.length,
    };

    if (sourceCounts.journalEntries + sourceCounts.moodCheckIns + sourceCounts.conversationMessages === 0) {
      await ref.update({
        status: "no_activity",
        sourceCounts,
        analysis: null,
        lockedUntil: null,
        completedAt: Timestamp.now(),
        updatedAt: Timestamp.now(),
      });
      return { status: "no_activity", attempts: claim.attempts };
    }

    payload.previousDays = await previousDays(uid, dateKey);

    const analysis = await completeJson(
      {
        apiKey: args.apiKey,
        model: args.model,
        purpose: "daily_analysis",
        reasoningEffort: "medium",
        temperature: 0.3,
        // The analysis plus the reflection, with room for reasoning.
        maxTokens: 5000,
        timeoutMs: 120000,
        maxRetries: 3,
        messages: [
          { role: "system", content: ANALYSIS_SYSTEM_PROMPT },
          { role: "user", content: JSON.stringify(payload) },
        ],
      },
      DailyAnalysisSchema,
    );

    await ref.update({
      status: "completed",
      analysis,
      sourceCounts,
      model: args.model,
      lockedUntil: null,
      error: null,
      completedAt: Timestamp.now(),
      updatedAt: Timestamp.now(),
    });
    return { status: "completed", attempts: claim.attempts };
  } catch (err) {
    const message = err instanceof LlmError ? err.message : "Analysis failed";
    logger.error("daily_analysis_failed", { uid, dateKey, attempts: claim.attempts, error: String(err) });
    await ref.update({
      status: "failed",
      error: message,
      // The app says whether this day will be tried again (the scheduler
      // gives up after limits.analysisMaxAttempts).
      willRetry: claim.attempts < limits.analysisMaxAttempts,
      lockedUntil: null,
      lastFailedAt: Timestamp.now(),
      updatedAt: Timestamp.now(),
    });
    return { status: "failed", attempts: claim.attempts, reason: message };
  }
}
