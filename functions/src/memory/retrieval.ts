/**
 * Long-term memory retrieval.
 *
 * `MemoryRetriever` is the seam for upgrading to semantic (embedding/vector)
 * search later: implement the interface and swap it in `defaultRetriever`
 * without touching the chat pipeline. The current implementation ranks by
 * keyword relevance, category intent, importance and recency.
 */
import { coverage, tokens } from "../lib/text";
import { daysBetween } from "../lib/time";
import { toDate } from "../lib/firestore";
import { loadActiveMemories } from "./store";
import type { MemoryCategory, StoredMemory } from "./types";
import { limits } from "../config";

export interface RetrievalQuery {
  uid: string;
  /** The new user message. */
  message: string;
  /** Recent turns in the active conversation, for topic continuity. */
  recentContext: string;
  now: Date;
  max: number;
}

export interface RankedMemory {
  memory: StoredMemory;
  score: number;
  why: string;
}

export interface MemoryRetriever {
  retrieve(query: RetrievalQuery): Promise<RankedMemory[]>;
}

/** Category hints: message wording that suggests a category is relevant. */
const CATEGORY_INTENT: Record<MemoryCategory, RegExp> = {
  goal: /\b(goal|plan|want to|hope to|trying to|working toward|aim|dream)\b/i,
  life_event: /\b(happened|since|after|when i|last (year|month|week)|moved|lost|graduat|started)\b/i,
  preference: /\b(prefer|like|love|hate|enjoy|favou?rite|rather)\b/i,
  habit_routine: /\b(routine|habit|every (day|morning|night)|usually|sleep|workout|exercise)\b/i,
  interest: /\b(hobby|into|interest|play|read|music|game|art|learn)\b/i,
  relationship: /\b(mom|mum|dad|mother|father|sister|brother|friend|partner|girlfriend|boyfriend|wife|husband|family|boss|coworker|teacher)\b/i,
  recurring_struggle: /\b(again|always|keep|struggl|anxious|overwhelm|stress|sad|lonely|tired|can'?t)\b/i,
  project: /\b(project|thesis|app|work on|building|assignment|startup|course)\b/i,
  communication_preference: /./, // always mildly relevant: shapes how Alex talks
  explicit_request: /./, // the user asked Alex to remember these
  personal_context: /\b(i am|i'm|my|me)\b/i,
};

/** Categories that apply to most conversations regardless of topic. */
const ALWAYS_RELEVANT = new Set<MemoryCategory>([
  "communication_preference",
  "explicit_request",
]);

export class KeywordMemoryRetriever implements MemoryRetriever {
  constructor(
    private readonly load: (uid: string, max: number) => Promise<StoredMemory[]> = loadActiveMemories,
  ) {}

  async retrieve(q: RetrievalQuery): Promise<RankedMemory[]> {
    const memories = await this.load(q.uid, limits.maxMemoriesScanned);
    if (memories.length === 0) return [];
    return rankMemories(memories, q);
  }
}

/** Pure ranking step (exported for tests). */
export function rankMemories(
  memories: StoredMemory[],
  q: Omit<RetrievalQuery, "uid">,
): RankedMemory[] {
  const messageTokens = [...new Set(tokens(q.message))];
  const contextTokens = [...new Set(tokens(q.recentContext))].filter(
    (t) => !messageTokens.includes(t),
  );

  const ranked: RankedMemory[] = [];
  for (const m of memories) {
    const doc = new Set(m.keywords ?? tokens(m.content));
    const direct = coverage(messageTokens, doc); // 0..1
    const topical = coverage(contextTokens, doc); // 0..1
    const matches = messageTokens.filter((t) => doc.has(t)).length;

    const intent = CATEGORY_INTENT[m.category]?.test(q.message) ? 1 : 0;
    const importance = (m.importance ?? 5) / 10;
    const lastUsed = toDate(m.lastReferencedAt) ?? toDate(m.updatedAt) ?? q.now;
    const recency = Math.exp(-daysBetween(q.now, lastUsed) / 30); // ~1 month decay

    let relevance = 0.55 * Math.min(1, direct * 2 + matches * 0.15) + 0.2 * topical + 0.1 * intent;
    if (ALWAYS_RELEVANT.has(m.category)) relevance = Math.max(relevance, 0.25);

    const score =
      relevance * 0.7 + importance * 0.2 + recency * 0.05 + (m.confidence ?? 0.7) * 0.05;

    // Require real relevance, except for always-relevant categories or very
    // important memories when the message is short and open-ended.
    const openEnded = messageTokens.length <= 3;
    const eligible =
      matches > 0 ||
      topical > 0.15 ||
      ALWAYS_RELEVANT.has(m.category) ||
      (openEnded && (m.importance ?? 0) >= 8);
    if (!eligible) continue;

    ranked.push({
      memory: m,
      score,
      why: matches > 0 ? "keyword" : topical > 0.15 ? "topic" : "importance",
    });
  }

  ranked.sort((a, b) => b.score - a.score);
  return ranked.filter((r) => r.score >= 0.22).slice(0, q.max);
}

export const defaultRetriever: MemoryRetriever = new KeywordMemoryRetriever();
