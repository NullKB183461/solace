/**
 * Privileged data operations that must run server-side: recursive deletes
 * and memory management (correction / removal). Ownership is implicit:
 * every path is built from the caller's verified uid.
 */
import { onCall, HttpsError, type CallableRequest } from "firebase-functions/v2/https";
import { getAuth } from "firebase-admin/auth";
import { logger } from "firebase-functions";
import { db, paths } from "../lib/firestore";
import { asRecord, requireRecentLogin, requireUid, requiredId } from "../lib/auth";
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
 * Deletes the caller's data. Requires a recent sign-in or password check.
 *
 * scope "content": journals, moods, conversations, memories, analyses and
 * the daily quote; the account, profile and settings stay.
 * scope "account": everything under users/{uid}, then the sign-in account
 * itself. Data goes first, so a failure never leaves data without an
 * account to delete it from; a second pass catches anything written by
 * background work (memory notes, reflections) while the first one ran.
 */
export async function deleteMyDataHandler(request: CallableRequest<unknown>) {
  const uid = requireUid(request);
  requireRecentLogin(request);
  const scope = asRecord(request.data ?? {}).scope === "account" ? "account" : "content";
  if (scope === "account") {
    await db.recursiveDelete(paths.user(uid));
    try {
      await getAuth().deleteUser(uid);
    } catch (err) {
      if ((err as { code?: string })?.code !== "auth/user-not-found") {
        logger.error("delete_auth_user_failed", { uid, error: String(err) });
        throw new HttpsError(
          "internal",
          "Your data was deleted, but we couldn't close your account. Please try again.",
        );
      }
    }
    await db.recursiveDelete(paths.user(uid));
    return { ok: true, scope, accountDeleted: true };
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
    // The user replaced the wording: don't keep what they corrected.
    clearHistory: true,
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
