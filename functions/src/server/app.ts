/**
 * Standalone HTTP backend for hosts without Cloud Functions (Firebase Spark
 * plan): Vercel, Render, or a local Node process.
 *
 *   POST /api/<callableName>   same callables as Cloud Functions, speaking the
 *                              Firebase callable protocol, so the Flutter app
 *                              uses httpsCallableFromUri with no other changes
 *   GET|POST /api/tick         daily-analysis scheduler, for a cron service;
 *                              requires "Authorization: Bearer <CRON_SECRET>"
 *   GET /api/health
 *
 * Callers are identified only by their verified Firebase ID token.
 */
import express, { type Request, type Response } from "express";
import { getAuth } from "firebase-admin/auth";
import { HttpsError, type CallableRequest } from "firebase-functions/v2/https";
import { logger } from "firebase-functions";
import { timingSafeEqual } from "crypto";
import "../lib/firestore"; // initialises the Admin SDK
import { sendAlexMessageHandler } from "../alex/chat";
import { processAfterReply } from "../alex/pipeline";
import { getDailyQuoteHandler } from "../quotes/dailyQuote";
import { processDueUsers, syncAnalysisSchedule, syncMyAnalysisHandler } from "../analysis/scheduler";
import {
  deleteConversationHandler,
  deleteMyDataHandler,
  deleteMyMemoryHandler,
  updateMyMemoryHandler,
} from "../account/data";
import { setAfterReplyRunner, setBackgroundRunner } from "../lib/background";

type Handler = (request: CallableRequest<unknown>) => Promise<unknown>;

const CALLABLES: Record<string, Handler> = {
  sendAlexMessage: sendAlexMessageHandler,
  getDailyQuote: getDailyQuoteHandler,
  deleteConversation: deleteConversationHandler,
  deleteMyData: deleteMyDataHandler,
  updateMyMemory: updateMyMemoryHandler,
  deleteMyMemory: deleteMyMemoryHandler,
  syncMyAnalysis: syncMyAnalysisHandler,
};

/**
 * A tick starts no new batch after this long. One batch of 5 analyses takes
 * well under a minute, so this stays inside Vercel Hobby's 300 s limit.
 */
const TICK_DEFAULT_BUDGET_MS = 180_000;
const TICK_MAX_BUDGET_MS = 200_000;

/** How the host keeps work alive after the response (Vercel: waitUntil). */
export type KeepAlive = (work: Promise<unknown>) => void;

// Replaces the onUserProfileWritten trigger: refresh each user's analysis
// schedule at most every 10 minutes per server instance.
const scheduleSyncedAt = new Map<string, number>();
async function syncScheduleOccasionally(uid: string): Promise<void> {
  const last = scheduleSyncedAt.get(uid) ?? 0;
  if (Date.now() - last < 10 * 60 * 1000) return;
  scheduleSyncedAt.set(uid, Date.now());
  await syncAnalysisSchedule(uid).catch((err) =>
    logger.warn("schedule_sync_failed", { uid, error: String(err) }),
  );
}

function sendError(res: Response, err: unknown): void {
  const e =
    err instanceof HttpsError
      ? err
      : new HttpsError("internal", "Something went wrong. Please try again.");
  if (!(err instanceof HttpsError)) logger.error("callable_failed", { error: String(err) });
  res.status(e.httpErrorCode.status).json({ error: e.toJSON() });
}

function bearer(req: Request): string | null {
  const m = /^Bearer\s+(.+)$/i.exec(req.header("authorization") ?? "");
  return m ? m[1].trim() : null;
}

function secretMatches(given: string | null, expected: string | undefined): boolean {
  if (!given || !expected) return false;
  const a = Buffer.from(given);
  const b = Buffer.from(expected);
  return a.length === b.length && timingSafeEqual(a, b);
}

export function createApp(keepAlive: KeepAlive = (p) => void p.catch(() => undefined)) {
  setAfterReplyRunner((uid, cid, replyIndex) => {
    keepAlive(
      processAfterReply(uid, cid, replyIndex).catch((err) =>
        logger.error("after_reply_failed", { uid, cid, error: String(err) }),
      ),
    );
  });
  setBackgroundRunner((work) => {
    keepAlive(work.catch((err) => logger.error("background_failed", { error: String(err) })));
  });

  const app = express();
  app.disable("x-powered-by");
  app.use(express.json({ limit: "64kb" }));

  app.get("/api/health", (_req, res) => {
    res.json({ ok: true });
  });

  const tick = async (req: Request, res: Response) => {
    if (!secretMatches(bearer(req), process.env.CRON_SECRET)) {
      res.status(401).json({ error: "unauthorized" });
      return;
    }
    // Small batches, repeated until the time budget runs out, keep each run
    // inside the host's time limit (Vercel Hobby: 300 s). Anyone left over
    // is still due and gets picked up by the next tick. Processed users are
    // rescheduled before the next batch is queried, so none repeat.
    const batch = Math.min(50, Math.max(1, Number(req.query.batch ?? 5) || 5));
    const budgetMs = Math.min(TICK_MAX_BUDGET_MS, Math.max(1000, Number(req.query.budgetMs) || TICK_DEFAULT_BUDGET_MS));
    const started = Date.now();
    const now = new Date();
    try {
      let processed = 0;
      const statuses: string[] = [];
      for (;;) {
        const result = await processDueUsers(now, batch);
        processed += result.processed;
        statuses.push(...result.outcomes.map((o) => o.status));
        if (result.processed < batch || Date.now() - started > budgetMs) break;
      }
      res.json({ processed, statuses });
    } catch (err) {
      logger.error("tick_failed", { error: String(err) });
      res.status(500).json({ error: "tick failed" });
    }
  };
  app.get("/api/tick", tick);
  app.post("/api/tick", tick);

  app.post("/api/:name", async (req: Request, res: Response) => {
    // Own keys only: "constructor", "toString" etc. must not resolve to
    // Object.prototype members.
    const name = String(req.params.name);
    const handler = Object.hasOwn(CALLABLES, name) ? CALLABLES[name] : undefined;
    if (!handler) {
      sendError(res, new HttpsError("not-found", "Unknown function."));
      return;
    }
    const token = bearer(req);
    if (!token) {
      sendError(res, new HttpsError("unauthenticated", "Please sign in to continue."));
      return;
    }
    let decoded;
    try {
      decoded = await getAuth().verifyIdToken(token);
    } catch {
      sendError(res, new HttpsError("unauthenticated", "Please sign in to continue."));
      return;
    }
    keepAlive(syncScheduleOccasionally(decoded.uid));

    const body = (req.body ?? {}) as { data?: unknown };
    const request = {
      auth: { uid: decoded.uid, token: decoded, rawToken: token },
      data: body.data ?? null,
      rawRequest: req,
      acceptsStreaming: false,
    } as unknown as CallableRequest<unknown>;
    try {
      const result = await handler(request);
      res.json({ result: result ?? null });
    } catch (err) {
      sendError(res, err);
    }
  });

  app.use((_req, res) => {
    res.status(404).json({ error: "not found" });
  });

  return app;
}
