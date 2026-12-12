/** Text helpers shared by retrieval, deduplication and safety filters. */

const STOPWORDS = new Set(
  (
    "a an the and or but if then so to of in on at for from with by about as into " +
    "is am are was were be been being do does did doing have has had having " +
    "i me my mine myself you your yours yourself he him his she her hers it its " +
    "we us our ours they them their theirs this that these those there here " +
    "what which who whom whose when where why how all any both each few more most " +
    "other some such no nor not only own same than too very can will just should " +
    "now also really get got gonna wanna like feel feeling felt think thought know " +
    "im ive dont didnt cant wont its thats youre theyre lot bit kind sort thing things " +
    "today yesterday tomorrow day time something anything everything nothing one " +
    "would could might may must shall let lets okay ok yeah yes oh hey hi hello " +
    "user alex said says tell told want wanted"
  ).split(/\s+/),
);

/** Very small suffix stripper so "studying" and "studies" share a stem. */
export function stem(word: string): string {
  let w = word;
  // No "-er" rule: it mangles nouns (sister, teacher, Flutter).
  for (const suffix of ["ingly", "edly", "ing", "ies", "ied", "ed", "es", "s", "ly"]) {
    if (w.length > suffix.length + 3 && w.endsWith(suffix)) {
      w = w.slice(0, -suffix.length);
      if (suffix === "ies" || suffix === "ied") w += "y";
      break;
    }
  }
  return w;
}

export function tokens(text: string): string[] {
  return (text.toLowerCase().match(/[a-z0-9']+/g) ?? [])
    .map((t) => t.replace(/'/g, ""))
    .filter((t) => t.length > 2 && !STOPWORDS.has(t))
    .map(stem);
}

/** Distinct stems, capped, for storing on memory documents. */
export function keywords(text: string, max = 24): string[] {
  const out: string[] = [];
  for (const t of tokens(text)) {
    if (!out.includes(t)) out.push(t);
    if (out.length >= max) break;
  }
  return out;
}

export function jaccard(a: Iterable<string>, b: Iterable<string>): number {
  const sa = new Set(a);
  const sb = new Set(b);
  if (sa.size === 0 || sb.size === 0) return 0;
  let inter = 0;
  for (const x of sa) if (sb.has(x)) inter++;
  return inter / (sa.size + sb.size - inter);
}

/** Share of [query] stems present in [doc] (0..1). */
export function coverage(query: string[], doc: Set<string>): number {
  if (query.length === 0) return 0;
  let hit = 0;
  for (const q of query) if (doc.has(q)) hit++;
  return hit / query.length;
}

/**
 * Detects content that must never be stored as a memory: passwords,
 * API keys/tokens, card numbers, government ids, one-time codes.
 */
export function looksSensitiveSecret(text: string): boolean {
  const t = text.toLowerCase();
  if (/\b(password|passcode|passphrase|pin code|api key|apikey|secret key|access token|private key|otp|one[- ]time code|seed phrase|recovery phrase|cvv|ssn|social security)\b/.test(t)) {
    return true;
  }
  if (/\b(?:\d[ -]?){13,19}\b/.test(text)) return true; // card-like numbers
  if (/\b(sk|gsk|pk|rk|xox[abp])[-_][a-z0-9_-]{12,}\b/i.test(text)) return true;
  if (/\b[A-Za-z0-9_-]{32,}\b/.test(text) && /\d/.test(text)) return true;
  return false;
}

const EMOTION_WORDS = [
  "sad", "down", "low", "lonely", "alone", "anxious", "anxiety", "worry", "worried",
  "stress", "stressed", "overwhelm", "overwhelmed", "tired", "exhausted", "burnout",
  "angry", "frustrat", "upset", "hurt", "cry", "crying", "scared", "afraid", "panic",
  "depress", "hopeless", "empty", "numb", "guilt", "shame", "happy", "excited",
  "proud", "grateful", "calm", "peace", "better", "worse", "mood", "feel", "feeling",
  "felt", "emotion", "week", "lately", "again", "always", "struggl", "cope", "coping",
];

/** True when the message is about feelings or how things have been going. */
export function hasEmotionalCue(text: string): boolean {
  const t = text.toLowerCase();
  return EMOTION_WORDS.some((w) => t.includes(w));
}

const CRISIS_PATTERNS = [
  /\b(kill|killing|end|ending|take|taking)\s+(myself|my life|my own life)\b/i,
  /\bsuicid/i,
  /\b(self[- ]?harm|hurt(ing)? myself|cut(ting)? myself)\b/i,
  /\b(don'?t|do not) want to (live|be alive|exist)\b/i,
  /\bbetter off (dead|without me)\b/i,
  /\bno reason to live\b/i,
];

export function hasCrisisSignal(text: string): boolean {
  return CRISIS_PATTERNS.some((p) => p.test(text));
}

const REMEMBER_CUE = /\b(remember (that|this)|don'?t forget|keep in mind|note that|for future reference|i want you to know)\b/i;

export function hasRememberCue(text: string): boolean {
  return REMEMBER_CUE.test(text);
}

/** The app renders plain text, so markdown emphasis/headings are removed. */
export function stripMarkdown(text: string): string {
  return text
    .replace(/\*\*(.+?)\*\*/g, "$1")
    .replace(/__(.+?)__/g, "$1")
    .replace(/(^|[\s(])\*(\S[^*\n]*?\S|\S)\*(?=[\s).,!?:;]|$)/g, "$1$2")
    .replace(/^#{1,6}\s+/gm, "")
    .replace(/^\s*[*•]\s+/gm, "- ")
    .replace(/\n{3,}/g, "\n\n")
    .trim();
}

export function clip(text: string, max: number): string {
  // No room left: nothing (slice(0, -1) would keep almost everything).
  if (max <= 0) return "";
  const t = text.trim();
  return t.length <= max ? t : `${t.slice(0, max - 1).trimEnd()}…`;
}

/** Heuristic title from the first message (refined later by the LLM). */
export function titleFrom(text: string): string {
  const words = text.trim().split(/\s+/);
  const title = words.slice(0, 6).join(" ");
  return clip(words.length > 6 ? `${title}…` : title, 60);
}
