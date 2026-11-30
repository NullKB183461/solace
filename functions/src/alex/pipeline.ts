/**
 * Background processing after each Alex reply (Firestore trigger), so the
 * user never waits for it:
 *  - conversation title refinement after the first exchange
 *  - rolling summary once a conversation outgrows the recent-message window
 *  - long-term memory extraction every few messages (or immediately when the
 *    user asks Alex to remember something)
 *
 * Triggers are delivered at least once, so each step claims its work with a
 * transaction on cursor fields to avoid duplicate LLM calls and memories.
 */
import { onDocumentCreated } from "firebase-functions/v2/firestore";
import { logger } from "firebase-functions";
import { z } from "zod";
import { db, paths } from "../lib/firestore";
import { completeJson } from "../lib/groq";
import { clip, hasRememberCue } from "../lib/text";
import { GROQ_ALEX_API_KEY, limits, models, REGION, secretValue } from "../config";
import { extractMemories, type ExcerptMessage } from "../memory/extraction";
import { SUMMARY_SYSTEM_PROMPT, TITLE_SYSTEM_PROMPT } from "./prompts";

interface MessageRow extends ExcerptMessage {
  index: number;
}

async function messagesInRange(
  uid: string,
  cid: string,
  fromIndex: number,
  toIndexExclusive: number,
): Promise<MessageRow[]> {
  if (toIndexExclusive <= fromIndex) return [];
  const snap = await paths
    .messages(uid, cid)
    .where("index", ">=", fromIndex)
    .where("index", "<", toIndexExclusive)
    .orderBy("index", "asc")
    .get();
  return snap.docs.map((d) => ({
    id: d.id,
    role: d.get("role") === "assistant" ? "assistant" : "user",
    content: String(d.get("content") ?? ""),
    index: Number(d.get("index") ?? 0),
  }));
}

/** Atomically advances [field] from its current value to [to] if still below it. */
async function claim(
  ref: FirebaseFirestore.DocumentReference,
  field: string,
  to: number,
): Promise<number | null> {
  return db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    if (!snap.exists) return null;
    const from = Number(snap.get(field) ?? 0);
    if (from >= to) return null;
    tx.update(ref, { [field]: to });
    return from;
  });
}

const TitleSchema = z.object({ title: z.string().min(2).max(80) });
const SummarySchema = z.object({ summary: z.string().min(10).max(2500) });

export const onAlexReplyCreated = onDocumentCreated(
  {
    document: "users/{uid}/conversations/{cid}/messages/{mid}",
    region: REGION,
    secrets: [GROQ_ALEX_API_KEY],
    timeoutSeconds: 120,
    memory: "512MiB",
    retry: false,
  },
  async (event) => {
    const snap = event.data;
    if (!snap || snap.get("role") !== "assistant") return;
    const { uid, cid } = event.params;
    await processAfterReply(uid, cid, Number(snap.get("index") ?? -1));
  },
);

/**
 * Title, rolling summary and memory extraction for one new Alex reply.
 * Safe to run more than once: each step claims its work in a transaction.
 */
export async function processAfterReply(uid: string, cid: string, replyIndexHint: number): Promise<void> {
    const convRef = paths.conversation(uid, cid);
    const conv = await convRef.get();
    if (!conv.exists) return;

    const apiKey = secretValue(GROQ_ALEX_API_KEY);
    const model = models.alex;
    const count = Number(conv.get("messageCount") ?? 0);
    const replyIndex = replyIndexHint >= 0 ? replyIndexHint : count - 1;

    // 1) Title after the first exchange.
    if (replyIndex === 1 && conv.get("titleSource") === "auto") {
      try {
        const first = await messagesInRange(uid, cid, 0, 2);
        const out = await completeJson(
          {
            apiKey,
            model,
            purpose: "conversation_title",
            temperature: 0.4,
            maxTokens: 200,
            messages: [
              { role: "system", content: TITLE_SYSTEM_PROMPT },
              {
                role: "user",
                content: first.map((m) => `${m.role.toUpperCase()}: ${clip(m.content, 600)}`).join("\n"),
              },
            ],
          },
          TitleSchema,
        );
        const title = out.title.replace(/["“”]/g, "").replace(/[.!?]+$/, "").trim();
        // Only replace the heuristic title; never overwrite a user rename.
        await db.runTransaction(async (tx) => {
          const s = await tx.get(convRef);
          if (s.get("titleSource") === "auto") {
            tx.update(convRef, { title: clip(title, 60), titleSource: "generated" });
          }
        });
      } catch (err) {
        logger.warn("title_generation_failed", { uid, cid, error: String(err) });
      }
    }

    // 2) Rolling summary of messages older than the recent window.
    const summarizedUpTo = Number(conv.get("summaryMessageCount") ?? 0);
    const keepRecent = limits.recentMessageWindow;
    const target = count - keepRecent;
    if (count >= limits.summaryTriggerCount && target - summarizedUpTo >= limits.summaryRefreshEvery) {
      const from = await claim(convRef, "summaryMessageCount", target);
      if (from !== null) {
        try {
          const older = await messagesInRange(uid, cid, from, target);
          const previous = (conv.get("summary") as string | null) ?? "";
          const out = await completeJson(
            {
              apiKey,
              model,
              purpose: "conversation_summary",
              reasoningEffort: "low",
              temperature: 0.3,
              maxTokens: 700,
              messages: [
                { role: "system", content: SUMMARY_SYSTEM_PROMPT },
                {
                  role: "user",
                  content:
                    `PREVIOUS SUMMARY:\n${previous || "(none)"}\n\nNEW MESSAGES:\n` +
                    older.map((m) => `${m.role === "user" ? "USER" : "ALEX"}: ${clip(m.content, 1200)}`).join("\n"),
                },
              ],
            },
            SummarySchema,
          );
          await convRef.update({ summary: out.summary.trim(), summaryUpdatedAt: new Date() });
        } catch (err) {
          // Roll back the claim so the next reply retries the summary.
          await convRef.update({ summaryMessageCount: from }).catch(() => undefined);
          logger.error("summary_failed", { uid, cid, error: String(err) });
        }
      }
    }

    // 3) Long-term memory extraction.
    const cursor = Number(conv.get("memoryCursor") ?? 0);
    const pending = count - cursor;
    const lastUser = await paths.messages(uid, cid).where("index", "==", replyIndex - 1).limit(1).get();
    const lastUserText = lastUser.empty ? "" : String(lastUser.docs[0].get("content") ?? "");
    const explicit = hasRememberCue(lastUserText) || /\bforget\b/i.test(lastUserText);
    if (pending >= limits.extractionEveryMessages || (explicit && pending > 0)) {
      const from = await claim(convRef, "memoryCursor", count);
      if (from !== null) {
        try {
          const contextStart = Math.max(0, from - limits.extractionLookbackMessages);
          const excerpt = await messagesInRange(uid, cid, contextStart, count);
          const outcome = await extractMemories({
            uid,
            conversationId: cid,
            messages: excerpt,
            apiKey,
            model,
          });
          logger.info("memory_extraction_done", {
            uid,
            cid,
            created: outcome.created.length,
            updated: outcome.updated.length,
            archived: outcome.archived.length,
            skipped: outcome.skipped.map((s) => s.reason),
          });
        } catch (err) {
          await convRef.update({ memoryCursor: from }).catch(() => undefined);
          logger.error("memory_extraction_failed", { uid, cid, error: String(err) });
        }
      }
    }
}
