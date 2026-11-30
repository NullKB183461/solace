/**
 * Daily reflection quote (API Ninjas).
 *
 * One quote per user per 24-hour cycle, stored at users/{uid}/daily_quote/current.
 * The client reads that document directly (Firestore offline cache gives
 * offline support) and only calls this function when it is missing or
 * expired. A transactional lease ensures concurrent calls cannot fetch two
 * different quotes; the API key stays on the server.
 */
import { onCall, HttpsError, type CallableRequest } from "firebase-functions/v2/https";
import { logger } from "firebase-functions";
import { db, paths, Timestamp } from "../lib/firestore";
import { requireUid } from "../lib/auth";
import { API_NINJAS_API_KEY, limits, REGION, secretValue } from "../config";

const ENDPOINT = "https://api.api-ninjas.com/v2/randomquotes";

/** Reflective categories, rotated by day. */
export const QUOTE_CATEGORIES = [
  "inspirational",
  "wisdom",
  "life",
  "hope",
  "happiness",
  "courage",
  "change",
  "mindfulness",
  "growth",
  "gratitude",
];

/** Used only when the API is unreachable and nothing is cached. */
export const FALLBACK_QUOTES: { quote: string; author: string }[] = [
  { quote: "Knowing yourself is the beginning of all wisdom.", author: "Aristotle" },
  { quote: "What lies behind us and what lies before us are tiny matters compared to what lies within us.", author: "Henry S. Haskins" },
  { quote: "The curious paradox is that when I accept myself just as I am, then I can change.", author: "Carl Rogers" },
  { quote: "Almost everything will work again if you unplug it for a few minutes, including you.", author: "Anne Lamott" },
  { quote: "Feelings are much like waves, we can't stop them from coming but we can choose which one to surf.", author: "Jonatan Mårtensson" },
  { quote: "Be patient toward all that is unsolved in your heart.", author: "Rainer Maria Rilke" },
  { quote: "You can't calm the storm, so stop trying. What you can do is calm yourself. The storm will pass.", author: "Timber Hawkeye" },
];

const LEASE_MS = 20_000;

interface QuoteDoc {
  quote: string;
  author: string;
  category: string | null;
  source: "api_ninjas" | "fallback";
  fetchedAt: FirebaseFirestore.Timestamp;
  expiresAt: FirebaseFirestore.Timestamp;
  leaseUntil?: FirebaseFirestore.Timestamp | null;
}

export interface QuoteResponse {
  quote: string;
  author: string;
  category: string | null;
  source: "api_ninjas" | "fallback";
  fetchedAt: string;
  expiresAt: string;
}

function toResponse(d: QuoteDoc): QuoteResponse {
  return {
    quote: d.quote,
    author: d.author,
    category: d.category,
    source: d.source,
    fetchedAt: d.fetchedAt.toDate().toISOString(),
    expiresAt: d.expiresAt.toDate().toISOString(),
  };
}

/** Accepts short, readable, reflective quotes. */
export function isSuitableQuote(q: { quote?: string; author?: string }): boolean {
  const text = (q.quote ?? "").trim();
  if (text.length < 20 || text.length > 240) return false;
  if (/https?:\/\//i.test(text)) return false;
  // Solace is a well-being app: skip quotes about death, violence, self-harm
  // or crude language, which could land badly on a hard day.
  if (
    /\b(die|dies|died|dying|death|dead|deadly|suicid\w*|kill\w*|murder\w*|blood\w*|gun|guns|war|wars|corpse|grave|sex\w*|damn|hell|stupid|idiot|hate)\b/i.test(
      text,
    )
  ) {
    return false;
  }
  if (/[a-z][?!.][A-Z]/.test(text)) return false; // run-together dialogue lines
  return true;
}

export async function fetchQuoteFromApi(
  apiKey: string,
  dayIndex: number,
): Promise<{ quote: string; author: string; category: string } | null> {
  for (let attempt = 0; attempt < 4; attempt++) {
    const category = QUOTE_CATEGORIES[(dayIndex + attempt) % QUOTE_CATEGORIES.length];
    const controller = new AbortController();
    const timer = setTimeout(() => controller.abort(), 8000);
    try {
      const res = await fetch(`${ENDPOINT}?categories=${encodeURIComponent(category)}`, {
        headers: { "X-Api-Key": apiKey },
        signal: controller.signal,
      });
      if (!res.ok) {
        logger.warn("quote_api_http_error", { status: res.status, attempt });
        if (res.status === 401 || res.status === 403) return null;
        continue;
      }
      const list = (await res.json()) as { quote?: string; author?: string }[];
      const pick = Array.isArray(list) ? list.find(isSuitableQuote) : undefined;
      if (pick) {
        return {
          quote: pick.quote!.trim().replace(/\s+/g, " "),
          author: (pick.author ?? "").trim().replace(/\s+/g, " ") || "Unknown",
          category,
        };
      }
    } catch (err) {
      logger.warn("quote_api_network_error", { attempt, error: String(err) });
    } finally {
      clearTimeout(timer);
    }
  }
  return null;
}

export async function getDailyQuoteHandler(request: CallableRequest<unknown>): Promise<QuoteResponse> {
    const uid = requireUid(request);
    const ref = paths.dailyQuote(uid);

    // Phase 1: serve a valid quote, or take the lease to fetch a new one.
    for (let wait = 0; wait < 6; wait++) {
      const decision = await db.runTransaction(async (tx) => {
        const snap = await tx.get(ref);
        const now = Date.now();
        const current = snap.exists ? (snap.data() as QuoteDoc) : null;
        // A doc holding only another request's lease has no quote yet.
        if (current?.expiresAt && current.expiresAt.toMillis() > now) {
          return { kind: "valid" as const, doc: current };
        }
        if (current?.leaseUntil && current.leaseUntil.toMillis() > now) {
          return { kind: "wait" as const };
        }
        tx.set(ref, { leaseUntil: Timestamp.fromMillis(now + LEASE_MS) }, { merge: true });
        return { kind: "fetch" as const, previous: current };
      });

      if (decision.kind === "valid") return toResponse(decision.doc);
      if (decision.kind === "wait") {
        await new Promise((r) => setTimeout(r, 1500));
        continue;
      }

      // Phase 2: we hold the lease; fetch and store.
      const now = new Date();
      const dayIndex = Math.floor(now.getTime() / 86_400_000);
      let fetched: { quote: string; author: string; category: string | null } | null = null;
      try {
        fetched = await fetchQuoteFromApi(secretValue(API_NINJAS_API_KEY), dayIndex);
      } catch (err) {
        logger.error("quote_fetch_failed", { error: String(err) });
      }

      const previous = decision.previous;
      let doc: QuoteDoc;
      if (fetched) {
        doc = {
          ...fetched,
          source: "api_ninjas",
          fetchedAt: Timestamp.fromDate(now),
          expiresAt: Timestamp.fromMillis(now.getTime() + limits.quoteTtlHours * 3_600_000),
          leaseUntil: null,
        };
      } else if (previous?.quote) {
        // API down: keep showing yesterday's quote, retry in an hour.
        doc = {
          ...previous,
          expiresAt: Timestamp.fromMillis(now.getTime() + 3_600_000),
          leaseUntil: null,
        };
      } else {
        const f = FALLBACK_QUOTES[dayIndex % FALLBACK_QUOTES.length];
        doc = {
          quote: f.quote,
          author: f.author,
          category: null,
          source: "fallback",
          fetchedAt: Timestamp.fromDate(now),
          expiresAt: Timestamp.fromMillis(now.getTime() + 3_600_000),
          leaseUntil: null,
        };
      }
      await ref.set(doc);
      return toResponse(doc);
    }
    throw new HttpsError("unavailable", "The daily quote is being prepared. Please try again.");
}

export const getDailyQuote = onCall(
  { region: REGION, secrets: [API_NINJAS_API_KEY], timeoutSeconds: 40 },
  getDailyQuoteHandler,
);
