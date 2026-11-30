/**
 * Privileged data operations that must run server-side: recursive deletes
 * and memory management (correction / removal). Ownership is implicit:
 * every path is built from the caller's verified uid.
 */
import { onCall, HttpsError, type CallableRequest } from "firebase-functions/v2/https";
import { db, paths } from "../lib/firestore";
import { asRecord, requireUid, requiredId } from "../lib/auth";
import { REGION } from "../config";
import { MEMORY_CATEGORIES, type MemoryCategory, type MemoryDoc } from "../memory/types";
import { archiveMemory, deleteMemory, rejectReason, updateMemory } from "../memory/store";

export async function deleteConversationHandler(request: CallableRequest<unknown>) {
  const uid = requireUid(request);
  const cid = requiredId(asRecord(request.data).conversationId, "conversationId");
  await db.recursiveDelete(paths.conversation(uid, cid));
  return { ok: true };
}
export const deleteConversation = onCall({ region: REGION }, deleteConversationHandler);

/**
 * Deletes the caller's data. scope "content": journals, moods, conversations,
 * memories, analyses, quote. scope "account": everything including the
 * profile and settings (called right before the auth account is deleted).
 */
export async function deleteMyDataHandler(request: CallableRequest<unknown>) {
  const uid = requireUid(request);
  const scope = asRecord(request.data ?? {}).scope === "account" ? "account" : "content";
  if (scope === "account") {
    await db.recursiveDelete(paths.user(uid));
    return { ok: true, scope };
  }
  await Promise.all([
    db.recursiveDelete(paths.journals(uid)),
    db.recursiveDelete(paths.moods(uid)),
    db.recursiveDelete(paths.conversations(uid)),
    db.recursiveDelete(paths.memories(uid)),
    db.recursiveDelete(paths.dailyAnalyses(uid)),
    db.recursiveDelete(paths.user(uid).collection("daily_quote")),
  ]);
  return { ok: true, scope };
}
export const deleteMyData = onCall({ region: REGION, timeoutSeconds: 300 }, deleteMyDataHandler);

/** Correct or archive one memory (for the memory management UI). */
export async function updateMyMemoryHandler(request: CallableRequest<unknown>) {
  const uid = requireUid(request);
  const data = asRecord(request.data);
  const memoryId = requiredId(data.memoryId, "memoryId");
  const snap = await paths.memories(uid).doc(memoryId).get();
  if (!snap.exists) throw new HttpsError("not-found", "Memory not found.");

  if (data.archive === true) {
    await archiveMemory(uid, memoryId, "archived by user");
    return { ok: true };
  }
  const content = typeof data.content === "string" ? data.content.trim() : "";
  if (content.length < 8 || content.length > 300) {
    throw new HttpsError("invalid-argument", "Memory text must be 8-300 characters.");
  }
  if (rejectReason(content)) {
    throw new HttpsError("invalid-argument", "That looks like sensitive information and can't be saved.");
  }
  const category = MEMORY_CATEGORIES.includes(data.category as MemoryCategory)
    ? (data.category as MemoryCategory)
    : undefined;
  await updateMemory(uid, { id: memoryId, ...(snap.data() as MemoryDoc) }, {
    content,
    category,
    basis: "stated", // a user correction is authoritative
    confidence: 1,
  });
  return { ok: true };
}
export const updateMyMemory = onCall({ region: REGION }, updateMyMemoryHandler);

export async function deleteMyMemoryHandler(request: CallableRequest<unknown>) {
  const uid = requireUid(request);
  const memoryId = requiredId(asRecord(request.data).memoryId, "memoryId");
  await deleteMemory(uid, memoryId);
  return { ok: true };
}
export const deleteMyMemory = onCall({ region: REGION }, deleteMyMemoryHandler);
