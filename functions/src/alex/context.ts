/**
 * Context assembly for one Alex reply:
 *  - short-term: recent messages of the active conversation (char budget) +
 *    rolling summary of older messages
 *  - long-term: ranked memories from the retriever
 *  - daily emotional context: relevant recent daily analyses + today's mood
 */
import { paths, toDate } from "../lib/firestore";
import { clip, coverage, hasEmotionalCue, tokens } from "../lib/text";
import { localDateKey, localDayRange } from "../lib/time";
import { limits } from "../config";
import type { ChatTurn } from "../lib/groq";
import type { MemoryRetriever, RankedMemory } from "../memory/retrieval";

export interface StoredMessage {
  id: string;
  role: "user" | "assistant";
  content: string;
  index: number;
  createdAt: Date | null;
}

/** Most recent messages, oldest first, within the window and char budget. */
export async function loadRecentMessages(
  uid: string,
  conversationId: string,
): Promise<StoredMessage[]> {
  const snap = await paths
    .messages(uid, conversationId)
    .orderBy("index", "desc")
    .limit(limits.recentMessageWindow)
    .get();
  const out: StoredMessage[] = [];
  let budget = limits.recentMessageCharBudget;
  for (const d of snap.docs) {
    const data = d.data();
    const content = String(data.content ?? "");
    if (budget - content.length < 0 && out.length >= 4) break;
    budget -= content.length;
    out.push({
      id: d.id,
      role: data.role === "assistant" ? "assistant" : "user",
      content,
      index: Number(data.index ?? 0),
      createdAt: toDate(data.createdAt),
    });
  }
  return out.reverse();
}

export function toChatTurns(messages: StoredMessage[]): ChatTurn[] {
  return messages.map((m) => ({ role: m.role, content: m.content }));
}

export async function retrieveMemories(
  retriever: MemoryRetriever,
  uid: string,
  message: string,
  recent: StoredMessage[],
  now: Date,
): Promise<RankedMemory[]> {
  const recentContext = recent
    .slice(-6)
    .map((m) => m.content)
    .join(" ");
  return retriever.retrieve({
    uid,
    message,
    recentContext,
    now,
    max: limits.maxMemoriesInPrompt,
  });
}

interface AnalysisDoc {
  date: string;
  status: string;
  analysis?: {
    overview?: string;
    themes?: { theme: string; description?: string }[];
    explicitEmotions?: { emotion: string }[];
    challenges?: { description: string }[];
    positiveDevelopments?: { description: string }[];
    keywords?: string[];
  };
}

/**
 * Picks at most [limits.maxDailyContextItems] recent daily analyses that relate
 * to the message. Daily analyses stay separate from long-term memory: they are
 * dated context, only used when the topic or emotional tone calls for it.
 */
export async function loadDailyContext(
  uid: string,
  message: string,
  recentText: string,
  now: Date,
  offsetMinutes: number,
): Promise<{ notes: string[]; todayLine: string | null }> {
  const emotional = hasEmotionalCue(message) || hasEmotionalCue(recentText);
  const queryTokens = [...new Set(tokens(`${message} ${recentText}`))];

  const notes: string[] = [];
  const snap = await paths
    .dailyAnalyses(uid)
    .where("status", "==", "completed")
    .orderBy("date", "desc")
    .limit(limits.dailyContextLookbackDays)
    .get();

  const scored = snap.docs
    .map((d) => d.data() as AnalysisDoc)
    .filter((a) => a.analysis?.overview)
    .map((a, i) => {
      const an = a.analysis!;
      const text = [
        an.overview,
        ...(an.themes ?? []).map((t) => `${t.theme} ${t.description ?? ""}`),
        ...(an.explicitEmotions ?? []).map((e) => e.emotion),
        ...(an.keywords ?? []),
      ].join(" ");
      const overlap = coverage(queryTokens, new Set(tokens(text)));
      const recency = 1 - i / Math.max(1, limits.dailyContextLookbackDays);
      return { a, score: overlap * 0.8 + recency * 0.2, overlap };
    })
    .filter((x) => x.overlap >= 0.12 || (emotional && x.score >= 0.15))
    .sort((x, y) => y.score - x.score)
    .slice(0, limits.maxDailyContextItems);

  for (const { a } of scored) {
    const an = a.analysis!;
    const themes = (an.themes ?? []).slice(0, 3).map((t) => t.theme).join(", ");
    notes.push(
      clip(`${a.date}: ${an.overview}${themes ? ` (themes: ${themes})` : ""}`, 420),
    );
  }

  // Today's mood check-in: a light, current signal for emotional messages.
  let todayLine: string | null = null;
  if (emotional) {
    const { start } = localDayRange(localDateKey(now, offsetMinutes), offsetMinutes);
    const moods = await paths
      .moods(uid)
      .where("date", ">=", start)
      .orderBy("date", "desc")
      .limit(1)
      .get();
    if (!moods.empty) {
      const m = moods.docs[0].data();
      const emotions = Array.isArray(m.emotions) ? m.emotions.slice(0, 4).join(", ") : "";
      todayLine = clip(
        `mood "${m.mood}"${emotions ? `, feeling ${emotions}` : ""}${m.note ? `, note: "${m.note}"` : ""}`,
        240,
      );
    }
  }
  return { notes, todayLine };
}
