/**
 * sendAlexMessage: the per-message pipeline.
 *
 *  authenticate -> load conversation + recent messages + summary
 *  -> retrieve long-term memories -> retrieve daily emotional context
 *  -> assemble system prompt for the conversation's mode -> call Alex LLM
 *  -> save user + assistant messages and conversation metadata atomically
 *  -> (asynchronously, via Firestore trigger) memory extraction + summaries
 */
import { onCall, HttpsError, type CallableRequest } from "firebase-functions/v2/https";
import { logger } from "firebase-functions";
import { randomUUID } from "crypto";
import { db, paths, Timestamp, FieldValue } from "../lib/firestore";
import { asRecord, optionalId, requireUid } from "../lib/auth";
import { complete, LlmError } from "../lib/groq";
import { clip, hasCrisisSignal, stripMarkdown, titleFrom } from "../lib/text";
import { clampOffset } from "../lib/time";
import { consumeAlexQuota } from "../lib/rateLimit";
import { GROQ_ALEX_API_KEY, limits, models, REGION, secretValue } from "../config";
import { defaultRetriever } from "../memory/retrieval";
import { touchMemories } from "../memory/store";
import { runAfterReply } from "../lib/background";
import { buildSystemPrompt, ALEX_MODES, type AlexMode } from "./prompts";
import {
  loadDailyContext,
  loadRecentMessages,
  retrieveMemories,
  toChatTurns,
} from "./context";

export interface SendResult {
  conversationId: string;
  title: string;
  mode: AlexMode;
  userMessage: { id: string; content: string; createdAt: string; index: number };
  assistantMessage: { id: string; content: string; createdAt: string; index: number; crisis: boolean };
}

function parseMode(value: unknown): AlexMode {
  return ALEX_MODES.includes(value as AlexMode) ? (value as AlexMode) : "friend";
}

function localTimeLabel(now: Date, offsetMinutes: number): string {
  const local = new Date(now.getTime() + offsetMinutes * 60000);
  const days = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"];
  const hh = local.getUTCHours();
  const mm = String(local.getUTCMinutes()).padStart(2, "0");
  return `${days[local.getUTCDay()]} ${hh}:${mm}`;
}

export async function sendAlexMessageHandler(request: CallableRequest<unknown>): Promise<SendResult> {
    const uid = requireUid(request);
    const data = asRecord(request.data);

    const text = typeof data.text === "string" ? data.text.trim() : "";
    if (!text) throw new HttpsError("invalid-argument", "Message is empty.");
    if (text.length > limits.maxUserMessageChars) {
      throw new HttpsError("invalid-argument", "Message is too long.");
    }
    const requestedMode = parseMode(data.mode);
    const clientMessageId = optionalId(data.clientMessageId, "clientMessageId");
    let conversationId = optionalId(data.conversationId, "conversationId");

    const now = new Date();
    const userSnap = await paths.user(uid).get();
    const profile = userSnap.data() ?? {};
    const offset = clampOffset(profile.utcOffsetMinutes);
    const userName =
      typeof profile.name === "string" && profile.name.trim()
        ? profile.name.trim().split(/\s+/)[0]
        : null;

    // --- conversation (created on first message)
    let isNew = false;
    let summary: string | null = null;
    let title = titleFrom(text);
    if (conversationId) {
      const convSnap = await paths.conversation(uid, conversationId).get();
      if (convSnap.exists) {
        const conv = convSnap.data()!;
        summary = typeof conv.summary === "string" && conv.summary ? conv.summary : null;
        title = typeof conv.title === "string" && conv.title ? conv.title : title;
      } else {
        // Client-generated id for a brand-new conversation.
        isNew = true;
      }
    } else {
      conversationId = paths.conversations(uid).doc().id;
      isNew = true;
    }
    const convRef = paths.conversation(uid, conversationId);

    // --- idempotency: a retried request returns the reply already saved
    const userMessageId = clientMessageId ?? randomUUID().replace(/-/g, "");
    if (!isNew) {
      const existing = await paths.messages(uid, conversationId).doc(userMessageId).get();
      if (existing.exists) {
        const replyId = existing.get("replyId") as string | undefined;
        const reply = replyId
          ? await paths.messages(uid, conversationId).doc(replyId).get()
          : null;
        if (reply?.exists) {
          return {
            conversationId,
            title,
            mode: requestedMode,
            userMessage: serialize(existing),
            assistantMessage: serialize(reply),
          };
        }
      }
    }

    // --- per-user limit (after the retry check: a retry of a message that
    // was already answered costs nothing)
    const crisis = hasCrisisSignal(text);
    await consumeAlexQuota(uid, crisis);

    // --- short-term context
    const recent = isNew ? [] : await loadRecentMessages(uid, conversationId);
    const recentText = recent.slice(-6).map((m) => m.content).join(" ");

    // --- long-term memory + daily context (in parallel)
    const [ranked, daily] = await Promise.all([
      retrieveMemories(defaultRetriever, uid, text, recent, now).catch((err) => {
        logger.error("memory_retrieval_failed", { uid, error: String(err) });
        return [];
      }),
      loadDailyContext(uid, text, recentText, now, offset).catch((err) => {
        logger.error("daily_context_failed", { uid, error: String(err) });
        return { notes: [] as string[], todayLine: null };
      }),
    ]);

    const system = buildSystemPrompt(
      requestedMode,
      {
        summary,
        memories: ranked.map((r) => ({
          content: r.memory.content,
          category: r.memory.category,
          basis: r.memory.basis,
        })),
        dailyNotes: daily.notes,
        todayLine: daily.todayLine,
      },
      { crisis, userName, localTime: localTimeLabel(now, offset) },
    );

    // --- generate
    let reply: string;
    try {
      reply = stripMarkdown(await complete({
        apiKey: secretValue(GROQ_ALEX_API_KEY),
        model: models.alex,
        purpose: "alex_reply",
        reasoningEffort: "low",
        temperature: requestedMode === "friend" ? 0.85 : 0.6,
        maxTokens: 900,
        timeoutMs: 45000,
        maxRetries: 2,
        messages: [
          { role: "system", content: system },
          ...toChatTurns(recent),
          { role: "user", content: text },
        ],
      }));
    } catch (err) {
      logger.error("alex_generation_failed", {
        uid,
        status: err instanceof LlmError ? err.status : null,
        error: String(err),
      });
      if (err instanceof LlmError && err.status === 429) {
        throw new HttpsError("resource-exhausted", "Alex is getting a lot of messages right now. Please try again in a moment.");
      }
      throw new HttpsError("unavailable", "Alex couldn't reply just now. Please try again.");
    }

    // --- persist both messages + metadata atomically
    const assistantMessageId = randomUUID().replace(/-/g, "");
    const memoryIds = ranked.map((r) => r.memory.id);
    const result = await db.runTransaction(async (tx) => {
      const convSnap = await tx.get(convRef);
      const count = convSnap.exists ? Number(convSnap.get("messageCount") ?? 0) : 0;
      const createdAt = Timestamp.now();
      const replyAt = Timestamp.fromMillis(createdAt.toMillis() + 1);

      const userDoc = {
        role: "user",
        content: text,
        index: count,
        createdAt,
        replyId: assistantMessageId,
        mode: requestedMode,
      };
      const assistantDoc = {
        role: "assistant",
        content: reply,
        index: count + 1,
        createdAt: replyAt,
        mode: requestedMode,
        meta: { memoryIds, dailyContextUsed: daily.notes.length, crisis },
      };
      tx.set(paths.messages(uid, conversationId!).doc(userMessageId), userDoc);
      tx.set(paths.messages(uid, conversationId!).doc(assistantMessageId), assistantDoc);

      if (convSnap.exists) {
        tx.update(convRef, {
          mode: requestedMode,
          updatedAt: replyAt,
          lastMessagePreview: clip(reply, 140),
          messageCount: FieldValue.increment(2),
        });
      } else {
        tx.set(convRef, {
          ownerId: uid,
          title,
          titleSource: "auto",
          mode: requestedMode,
          createdAt,
          updatedAt: replyAt,
          lastMessagePreview: clip(reply, 140),
          messageCount: 2,
          summary: null,
          summaryMessageCount: 0,
          memoryCursor: 0,
          schemaVersion: 1,
        });
      }
      return {
        user: { id: userMessageId, content: text, createdAt: createdAt.toDate().toISOString(), index: count },
        assistant: {
          id: assistantMessageId,
          content: reply,
          createdAt: replyAt.toDate().toISOString(),
          index: count + 1,
          crisis,
        },
      };
    });

    // Outside Cloud Functions there is no Firestore trigger, so the host
    // runs the post-reply work (memory, summary, title) itself.
    runAfterReply(uid, conversationId!, result.assistant.index);

    // Awaited: background work after a callable returns is not guaranteed.
    await touchMemories(uid, memoryIds).catch((err) =>
      logger.warn("memory_touch_failed", { uid, error: String(err) }),
    );

    return {
      conversationId,
      title,
      mode: requestedMode,
      userMessage: result.user,
      assistantMessage: result.assistant,
    };
}

export const sendAlexMessage = onCall(
  {
    region: REGION,
    secrets: [GROQ_ALEX_API_KEY],
    timeoutSeconds: 90,
    memory: "512MiB",
    enforceAppCheck: false,
  },
  sendAlexMessageHandler,
);

function serialize(doc: FirebaseFirestore.DocumentSnapshot) {
  const d = doc.data() ?? {};
  const createdAt = d.createdAt instanceof Timestamp ? d.createdAt.toDate() : new Date();
  return {
    id: doc.id,
    content: String(d.content ?? ""),
    createdAt: createdAt.toISOString(),
    index: Number(d.index ?? 0),
    crisis: Boolean(d.meta?.crisis),
  };
}
