/**
 * Memory persistence: create / update / archive / delete with deduplication.
 * Everything is scoped to users/{uid}/memories, so one user's memories can
 * never touch another's.
 */
import { paths, Timestamp, FieldValue } from "../lib/firestore";
import { jaccard, keywords, looksSensitiveSecret } from "../lib/text";
import type { MemoryCategory, MemoryDoc, StoredMemory, MemoryBasis } from "./types";

export const MEMORY_SCHEMA_VERSION = 1;

export async function loadActiveMemories(
  uid: string,
  max: number,
): Promise<StoredMemory[]> {
  const snap = await paths
    .memories(uid)
    .where("isActive", "==", true)
    .orderBy("importance", "desc")
    .limit(max)
    .get();
  return snap.docs.map((d) => ({ id: d.id, ...(d.data() as MemoryDoc) }));
}

/** Finds an active memory that says essentially the same thing. */
export function findDuplicate(
  content: string,
  category: MemoryCategory | undefined,
  existing: StoredMemory[],
  excludeId?: string,
): StoredMemory | null {
  const kw = keywords(content, 40);
  let best: StoredMemory | null = null;
  let bestScore = 0;
  for (const m of existing) {
    if (m.id === excludeId) continue;
    const sim = jaccard(kw, m.keywords ?? keywords(m.content, 40));
    // Same fact is often filed under neighbouring categories (goal vs
    // project), so cross-category matches only need a slightly higher bar.
    const threshold = category && m.category === category ? 0.5 : 0.6;
    if (sim >= threshold && sim > bestScore) {
      best = m;
      bestScore = sim;
    }
  }
  return best;
}

export interface NewMemoryInput {
  content: string;
  category: MemoryCategory;
  context: string;
  basis: MemoryBasis;
  importance: number;
  confidence: number;
  sourceConversationId: string | null;
  sourceMessageId: string | null;
}

export function rejectReason(content: string): string | null {
  if (looksSensitiveSecret(content)) return "sensitive_secret";
  if (content.trim().length < 8) return "too_short";
  return null;
}

export async function createMemory(
  uid: string,
  input: NewMemoryInput,
): Promise<string> {
  const now = Timestamp.now();
  const doc: MemoryDoc = {
    content: input.content.trim(),
    category: input.category,
    context: input.context.trim(),
    basis: input.basis,
    keywords: keywords(`${input.content} ${input.context}`),
    sourceConversationId: input.sourceConversationId,
    sourceMessageId: input.sourceMessageId,
    importance: Math.round(input.importance),
    confidence: Math.round(input.confidence * 100) / 100,
    isActive: true,
    createdAt: now,
    updatedAt: now,
    lastReferencedAt: null,
    referenceCount: 0,
    archivedAt: null,
    archiveReason: null,
    history: [],
    schemaVersion: MEMORY_SCHEMA_VERSION,
  };
  const ref = await paths.memories(uid).add(doc);
  return ref.id;
}

export interface MemoryPatch {
  content?: string;
  category?: MemoryCategory;
  context?: string;
  basis?: MemoryBasis;
  importance?: number;
  confidence?: number;
  sourceConversationId?: string | null;
  sourceMessageId?: string | null;
  /** Drop earlier wordings (a user correction replaces them). */
  clearHistory?: boolean;
}

/**
 * Updates in place, keeping the previous wording in a short history,
 * unless [MemoryPatch.clearHistory] is set.
 */
export async function updateMemory(
  uid: string,
  current: StoredMemory,
  patch: MemoryPatch,
): Promise<void> {
  const now = Timestamp.now();
  const content = (patch.content ?? current.content).trim();
  const context = (patch.context ?? current.context).trim();
  const changedText = content !== current.content;
  const history = patch.clearHistory
    ? []
    : changedText
    ? [{ content: current.content, changedAt: now }, ...(current.history ?? [])].slice(0, 5)
    : current.history ?? [];

  await paths.memories(uid).doc(current.id).update({
    content,
    context,
    category: patch.category ?? current.category,
    basis: patch.basis ?? current.basis,
    importance: Math.round(patch.importance ?? current.importance),
    confidence:
      Math.round((patch.confidence ?? current.confidence) * 100) / 100,
    keywords: keywords(`${content} ${context}`),
    sourceConversationId:
      patch.sourceConversationId ?? current.sourceConversationId ?? null,
    sourceMessageId: patch.sourceMessageId ?? current.sourceMessageId ?? null,
    isActive: true,
    history,
    updatedAt: now,
  });
}

export async function archiveMemory(
  uid: string,
  memoryId: string,
  reason: string,
): Promise<void> {
  await paths.memories(uid).doc(memoryId).update({
    isActive: false,
    archivedAt: Timestamp.now(),
    archiveReason: reason.slice(0, 200),
    updatedAt: Timestamp.now(),
  });
}

export async function deleteMemory(uid: string, memoryId: string): Promise<void> {
  await paths.memories(uid).doc(memoryId).delete();
}

/** Marks memories as used in a reply (feeds recency in ranking). */
export async function touchMemories(uid: string, ids: string[]): Promise<void> {
  if (ids.length === 0) return;
  const batch = paths.memories(uid).firestore.batch();
  const now = Timestamp.now();
  for (const id of ids) {
    batch.update(paths.memories(uid).doc(id), {
      lastReferencedAt: now,
      referenceCount: FieldValue.increment(1),
    });
  }
  await batch.commit();
}
