/**
 * Memory extraction: decides what (if anything) from recent messages is worth
 * remembering long term, and reconciles it with existing memories.
 * Runs asynchronously from a Firestore trigger, never inside Alex's reply.
 */
import { logger } from "firebase-functions";
import { completeJson } from "../lib/groq";
import { clip, keywords, jaccard } from "../lib/text";
import {
  archiveMemory,
  createMemory,
  findDuplicate,
  loadActiveMemories,
  rejectReason,
  updateMemory,
} from "./store";
import { ExtractionSchema, MEMORY_CATEGORIES, type StoredMemory } from "./types";
import { limits } from "../config";
import { paths } from "../lib/firestore";

export const EXTRACTION_SYSTEM_PROMPT = `You are the memory curator for Alex, an AI companion in the journaling app Solace.
You read a short excerpt of a conversation between the user and Alex, plus the user's existing long-term memories, and decide which memory operations to perform.

Purpose: keep a small, accurate set of facts that will genuinely help Alex understand this user in FUTURE conversations.

SAVE only information that is durable and useful later, such as:
- long-term goals and ambitions; ongoing projects
- significant life experiences or events
- stable preferences, interests, habits and routines
- important relationships the user talks about (by role or name as the user used it)
- recurring concerns or struggles the user describes
- how the user likes Alex to communicate
- anything the user explicitly asks Alex to remember (category "explicit_request")

DO NOT save:
- casual chit-chat, greetings, one-off questions, or temporary details (what they ate, today's weather, a one-time errand)
- anything Alex said that the user did not confirm
- guesses or diagnoses presented as facts
- passwords, PINs, API keys, tokens, account or card numbers, addresses, ID numbers, or other security-sensitive data
- sensitive details (health conditions, sexuality, religion, finances, legal issues) UNLESS the user clearly shared them as important ongoing context they would want Alex to keep in mind; if in doubt, skip
- information about other people beyond what is needed to understand the user

RULES
1. Only use what is in the excerpt. Never invent details.
2. basis = "stated" when the user explicitly said it; "inferred" only for careful, well-supported interpretations (confidence must then be >= 0.8 and the content must be phrased tentatively, e.g. "Seems to ...").
3. Write each memory as one concise third-person sentence about "the user" (max ~25 words), self-contained and understandable without the conversation.
4. Before creating, check existing memories. If one covers the same fact, use "update" with its memoryId instead of "create". Never create duplicates. One fact = one memory: a goal and a project about the same thing belong in a single memory.
5. If the user corrects or changes something (new goal, ended relationship, changed preference), "update" the existing memory to the new truth. If a memory is now simply wrong or no longer true and has no replacement, "archive" it.
6. Respect requests to forget: if the user asks Alex to forget something, "archive" the matching memory.
7. importance 1-10: 9-10 core identity/goals or explicit requests; 6-8 meaningful ongoing context; below 5 do not save.
8. sourceMessageId: the id of the user message the fact came from.
9. Most excerpts contain nothing worth saving. Returning {"operations": []} is normal and correct.

Categories: ${MEMORY_CATEGORIES.join(", ")}.

Respond with ONLY a JSON object:
{"operations":[
 {"action":"create","content":"...","category":"goal","context":"short topic label","basis":"stated","importance":7,"confidence":0.9,"sourceMessageId":"...","reason":"why this is worth remembering"},
 {"action":"update","memoryId":"<existing id>","content":"<new full sentence>","importance":8,"confidence":0.9,"sourceMessageId":"...","reason":"what changed"},
 {"action":"archive","memoryId":"<existing id>","reason":"why"}
]}`;

export interface ExcerptMessage {
  id: string;
  role: "user" | "assistant";
  content: string;
}

export interface ExtractionOutcome {
  created: string[];
  updated: string[];
  archived: string[];
  skipped: { reason: string; content?: string }[];
}

/** Picks existing memories most related to the excerpt (keeps the prompt small). */
export function relatedMemories(
  excerpt: string,
  existing: StoredMemory[],
  max = 40,
): StoredMemory[] {
  const kw = keywords(excerpt, 80);
  return existing
    .map((m) => ({ m, s: jaccard(kw, m.keywords ?? []) + (m.importance ?? 0) / 100 }))
    .sort((a, b) => b.s - a.s)
    .slice(0, max)
    .map((x) => x.m);
}

export async function extractMemories(args: {
  uid: string;
  conversationId: string;
  messages: ExcerptMessage[];
  apiKey: string;
  model: string;
}): Promise<ExtractionOutcome> {
  const outcome: ExtractionOutcome = { created: [], updated: [], archived: [], skipped: [] };
  const userMessages = args.messages.filter((m) => m.role === "user");
  if (userMessages.length === 0) return outcome;

  const existing = await loadActiveMemories(args.uid, limits.maxMemoriesScanned);
  const excerptText = args.messages.map((m) => m.content).join("\n");
  const related = relatedMemories(excerptText, existing);

  const memoryBlock = related.length
    ? related
        .map((m) => `- id=${m.id} [${m.category}; importance ${m.importance}; ${m.basis}] ${m.content}`)
        .join("\n")
    : "(none yet)";

  const transcript = args.messages
    .map((m) => `[${m.role === "user" ? "USER" : "ALEX"} id=${m.id}] ${clip(m.content, 1500)}`)
    .join("\n");

  const result = await completeJson(
    {
      apiKey: args.apiKey,
      model: args.model,
      purpose: "memory_extraction",
      reasoningEffort: "medium",
      temperature: 0.2,
      maxTokens: 1400,
      timeoutMs: 60000,
      messages: [
        { role: "system", content: EXTRACTION_SYSTEM_PROMPT },
        {
          role: "user",
          content: `EXISTING MEMORIES:\n${memoryBlock}\n\nCONVERSATION EXCERPT:\n${transcript}`,
        },
      ],
    },
    ExtractionSchema,
  );

  // The model call can take a while: if the conversation (or the whole
  // account) was deleted meanwhile, save nothing from it.
  const stillThere = await paths.conversation(args.uid, args.conversationId).get();
  if (!stillThere.exists) {
    outcome.skipped.push({ reason: "conversation_deleted" });
    return outcome;
  }

  const byId = new Map(existing.map((m) => [m.id, m]));
  const validMessageIds = new Set(args.messages.map((m) => m.id));
  const ops = result.operations.slice(0, limits.maxExtractionOps);

  for (const op of ops) {
    try {
      if (op.action === "archive") {
        if (!byId.has(op.memoryId)) {
          outcome.skipped.push({ reason: "unknown_memory" });
          continue;
        }
        await archiveMemory(args.uid, op.memoryId, op.reason || "superseded");
        byId.delete(op.memoryId);
        outcome.archived.push(op.memoryId);
        continue;
      }

      const content = op.content.trim();
      const rejected = rejectReason(content);
      if (rejected) {
        outcome.skipped.push({ reason: rejected });
        continue;
      }
      const sourceMessageId =
        op.sourceMessageId && validMessageIds.has(op.sourceMessageId) ? op.sourceMessageId : null;

      if (op.action === "update") {
        const current = byId.get(op.memoryId);
        if (!current) {
          outcome.skipped.push({ reason: "unknown_memory", content });
          continue;
        }
        if ((op.basis ?? current.basis) === "inferred" && (op.confidence ?? current.confidence) < 0.8) {
          outcome.skipped.push({ reason: "low_confidence_inference", content });
          continue;
        }
        await updateMemory(args.uid, current, {
          content,
          category: op.category,
          context: op.context,
          basis: op.basis,
          importance: op.importance,
          confidence: op.confidence,
          sourceConversationId: args.conversationId,
          sourceMessageId,
        });
        outcome.updated.push(current.id);
        // Collapse any other active memory that now duplicates this one.
        const dup = findDuplicate(content, op.category ?? current.category, [...byId.values()], current.id);
        if (dup) {
          await archiveMemory(args.uid, dup.id, `merged into ${current.id}`);
          byId.delete(dup.id);
          outcome.archived.push(dup.id);
        }
        continue;
      }

      // create
      if (op.importance < 5) {
        outcome.skipped.push({ reason: "low_importance", content });
        continue;
      }
      if (op.confidence < 0.6 || (op.basis === "inferred" && op.confidence < 0.8)) {
        outcome.skipped.push({ reason: "low_confidence", content });
        continue;
      }
      const dup = findDuplicate(content, op.category, [...byId.values()]);
      if (dup) {
        await updateMemory(args.uid, dup, {
          content: content.length >= dup.content.length ? content : dup.content,
          importance: Math.max(dup.importance, op.importance),
          confidence: Math.max(dup.confidence, op.confidence),
          sourceConversationId: args.conversationId,
          sourceMessageId,
        });
        outcome.updated.push(dup.id);
        continue;
      }
      const id = await createMemory(args.uid, {
        content,
        category: op.category,
        context: op.context,
        basis: op.basis,
        importance: op.importance,
        confidence: op.confidence,
        sourceConversationId: args.conversationId,
        sourceMessageId,
      });
      // Keep the in-memory view current so later ops in this batch dedupe.
      byId.set(id, {
        id,
        content,
        category: op.category,
        context: op.context,
        basis: op.basis,
        keywords: keywords(`${content} ${op.context}`),
        importance: op.importance,
        confidence: op.confidence,
      } as StoredMemory);
      outcome.created.push(id);
    } catch (err) {
      logger.error("memory_op_failed", { uid: args.uid, action: op.action, error: String(err) });
    }
  }

  return outcome;
}
