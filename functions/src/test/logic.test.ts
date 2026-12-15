/**
 * Unit tests for pure backend logic (no network, no Firestore).
 * Run: npm test   (inside functions/)
 */
import { test } from "node:test";
import assert from "node:assert/strict";
import { Timestamp } from "firebase-admin/firestore";
import { localDateKey, localDayRange, nextLocalTime, previousLocalDateKey } from "../lib/time";
import { clip, hasCrisisSignal, hasRememberCue, jaccard, keywords, looksSensitiveSecret, stem, stripMarkdown } from "../lib/text";
import { rankMemories } from "../memory/retrieval";
import { findDuplicate } from "../memory/store";
import { isSuitableQuote } from "../quotes/dailyQuote";
import { parseEnv } from "../config";
import { buildSystemPrompt } from "../alex/prompts";
import { checkQuota } from "../lib/rateLimit";
import { requireRecentLogin } from "../lib/auth";
import { errorCodeFrom } from "../lib/groq";
import type { CallableRequest } from "firebase-functions/v2/https";
import { DailyAnalysisSchema, REFLECTION_PARTS } from "../analysis/schema";
import { ANALYSIS_SYSTEM_PROMPT } from "../analysis/prompts";
import { ExtractionSchema, type StoredMemory } from "../memory/types";

const ts = (d: Date) => Timestamp.fromDate(d);

function memory(partial: Partial<StoredMemory> & { id: string; content: string }): StoredMemory {
  return {
    category: "personal_context",
    context: "",
    basis: "stated",
    keywords: keywords(partial.content),
    sourceConversationId: null,
    sourceMessageId: null,
    importance: 6,
    confidence: 0.9,
    isActive: true,
    createdAt: ts(new Date("2026-11-01")),
    updatedAt: ts(new Date("2026-11-01")),
    lastReferencedAt: null,
    referenceCount: 0,
    schemaVersion: 1,
    ...partial,
  } as StoredMemory;
}

test("local day range respects the UTC offset (Manila, +08:00)", () => {
  const { start, end } = localDayRange("2026-11-28", 480);
  assert.equal(start.toISOString(), "2026-11-27T16:00:00.000Z");
  assert.equal(end.toISOString(), "2026-11-28T16:00:00.000Z");
  assert.equal(localDateKey(new Date("2026-11-27T17:00:00Z"), 480), "2026-11-28");
});

test("previous local day and next 00:30 local", () => {
  const now = new Date("2026-11-28T16:45:00Z"); // 00:45 on Nov 29 in +08:00
  assert.equal(previousLocalDateKey(now, 480), "2026-11-28");
  const next = nextLocalTime(now, 480, 0, 30);
  assert.equal(next.toISOString(), "2026-11-29T16:30:00.000Z"); // Nov 30 00:30 local
  const before = nextLocalTime(new Date("2026-11-28T16:10:00Z"), 480, 0, 30);
  assert.equal(before.toISOString(), "2026-11-28T16:30:00.000Z");
});

test("stemming and keywords drop stopwords", () => {
  assert.equal(stem("studying"), "study");
  assert.equal(stem("studies"), "study");
  assert.deepEqual(keywords("I really want to learn Flutter programming"), ["learn", "flutter", "programm"]);
});

test("secret detection blocks credentials but not normal sentences", () => {
  assert.ok(looksSensitiveSecret("my password is hunter2"));
  assert.ok(looksSensitiveSecret("key gsk_abcdefghijklmnop1234567890"));
  assert.ok(looksSensitiveSecret("card 4111 1111 1111 1111"));
  assert.ok(!looksSensitiveSecret("The user is training for a half marathon in March."));
});

test("crisis and remember cues", () => {
  assert.ok(hasCrisisSignal("sometimes I want to end my life"));
  assert.ok(hasCrisisSignal("I've been thinking about suicide"));
  assert.ok(!hasCrisisSignal("this deadline is killing me lol"));
  assert.ok(hasRememberCue("Please remember that my sister is called Mia"));
  assert.ok(!hasRememberCue("I can't remember where I put my keys"));
});

test("retrieval ranks the relevant memory first and skips unrelated ones", () => {
  const now = new Date("2026-11-28T10:00:00Z");
  const mems = [
    memory({ id: "goal", content: "The user is learning Flutter to build a journaling app.", category: "project", importance: 8 }),
    memory({ id: "pet", content: "The user has a cat named Mochi.", category: "personal_context", importance: 5 }),
    memory({ id: "style", content: "The user prefers short, direct replies.", category: "communication_preference", importance: 7 }),
  ];
  const ranked = rankMemories(mems, {
    message: "I got stuck on my Flutter app again today",
    recentContext: "",
    now,
    max: 8,
  });
  assert.equal(ranked[0].memory.id, "goal");
  assert.ok(ranked.some((r) => r.memory.id === "style"), "communication preferences always eligible");
  assert.ok(!ranked.some((r) => r.memory.id === "pet"), "unrelated memory excluded");
});

test("duplicate detection catches restated facts", () => {
  const existing = [memory({ id: "a", content: "The user is learning Flutter to build a journaling app.", category: "project" })];
  const dup = findDuplicate("The user is building a journaling app while learning Flutter.", "project", existing);
  assert.equal(dup?.id, "a");
  assert.equal(findDuplicate("The user enjoys hiking on weekends.", "interest", existing), null);
});

test("jaccard similarity", () => {
  assert.equal(jaccard(["a", "b"], ["a", "b"]), 1);
  assert.equal(jaccard(["a"], ["b"]), 0);
});

test("quote suitability filter", () => {
  assert.ok(isSuitableQuote({ quote: "Be patient toward all that is unsolved in your heart." }));
  assert.ok(!isSuitableQuote({ quote: "Short." }));
  assert.ok(!isSuitableQuote({ quote: "x".repeat(300) }));
  assert.ok(!isSuitableQuote({ quote: "So you've stopped thinking you're going to die?Oh, I'm more certain of it than ever." }));
  assert.ok(!isSuitableQuote({ quote: "Death is not the opposite of life, but a part of it." }));
});

test("markdown is stripped from replies", () => {
  assert.equal(
    stripMarkdown("**Feeling unsure** – the project looks big.\n* one\n## Steps\n*gently* try"),
    "Feeling unsure – the project looks big.\n- one\nSteps\ngently try",
  );
  assert.equal(stripMarkdown("2 * 3 = 6"), "2 * 3 = 6");
});

test("no memories -> prompt forbids claiming to remember", () => {
  const p = buildSystemPrompt(
    { summary: null, memories: [], dailyNotes: [], todayLine: null },
    { crisis: false, userName: null, localTime: null },
  );
  assert.match(p, /none were found for this message/);
});

test(".env parser handles comments and quotes", () => {
  const env = parseEnv("# c\nA=1\nB = \"two\"\n\nC='three'\nBAD\n");
  assert.deepEqual(env, { A: "1", B: "two", C: "three" });
});

test("Alex has one psychologically informed identity, with no conversation modes", () => {
  const p = buildSystemPrompt(
    { summary: null, memories: [], dailyNotes: [], todayLine: null },
    { crisis: false, userName: null, localTime: null },
  );
  assert.match(p, /HOW YOU SUPPORT \(PSYCHOLOGICALLY INFORMED, NOT THERAPY\)/);
  assert.match(p, /reflective, open questions/);
  assert.doesNotMatch(p, /CURRENT MODE|FRIEND|Reddit/);
});

test("memories, summary and crisis addendum are injected into the prompt", () => {
  const ctx = {
    summary: "They talked about exams.",
    memories: [{ content: "The user has exams in December.", category: "life_event", basis: "stated" }],
    dailyNotes: ["2026-11-27: felt anxious about exams"],
    todayLine: null,
  };
  const calm = buildSystemPrompt(ctx, { crisis: false, userName: "Kai", localTime: "Friday 21:00" });
  const crisis = buildSystemPrompt(ctx, { crisis: true, userName: null, localTime: null });
  assert.match(calm, /The user's name is Kai/);
  assert.match(calm, /The user has exams in December/);
  assert.match(calm, /They talked about exams/);
  assert.doesNotMatch(calm, /IMPORTANT FOR THIS REPLY/);
  assert.match(crisis, /IMPORTANT FOR THIS REPLY/);
});

test("schemas reject malformed LLM output", () => {
  assert.equal(ExtractionSchema.safeParse({ operations: [{ action: "create", content: "x" }] }).success, false);
  assert.equal(ExtractionSchema.safeParse({ operations: [] }).success, true);
  assert.equal(DailyAnalysisSchema.safeParse({ overview: "x" }).success, false);
});

test("message limit: per minute, per day, and urgent messages", () => {
  const limits = { perMinute: 2, perDay: 3, urgent: false };
  const t0 = Date.parse("2026-12-04T10:00:00Z");
  const a = checkQuota(undefined, t0, limits);
  assert.ok(a.ok);
  const b = checkQuota(a.ok ? a.next : undefined, t0 + 1000, limits);
  assert.ok(b.ok);
  // Third message in the same minute is refused...
  const c = checkQuota(b.ok ? b.next : undefined, t0 + 2000, limits);
  assert.deepEqual(c, { ok: false, reason: "minute" });
  // ...unless it may signal a crisis.
  assert.ok(checkQuota(b.ok ? b.next : undefined, t0 + 2000, { ...limits, urgent: true }).ok);
  // A new minute resets the minute count, not the day count.
  const d = checkQuota(b.ok ? b.next : undefined, t0 + 61_000, limits);
  assert.ok(d.ok && d.next.minuteCount === 1 && d.next.dayCount === 3);
  const e = checkQuota(d.ok ? d.next : undefined, t0 + 125_000, limits);
  assert.deepEqual(e, { ok: false, reason: "day" });
  // Urgent messages get a little extra daily room.
  assert.ok(checkQuota(d.ok ? d.next : undefined, t0 + 125_000, { ...limits, urgent: true }).ok);
  // The next UTC day starts fresh.
  const f = checkQuota(d.ok ? d.next : undefined, Date.parse("2026-12-05T00:00:01Z"), limits);
  assert.ok(f.ok && f.next.dayCount === 1);
});

test("deleting data needs a recent sign-in", () => {
  const req = (authTime?: number) =>
    ({ auth: { uid: "u1", token: authTime === undefined ? {} : { auth_time: authTime } } }) as unknown as CallableRequest<unknown>;
  const now = 1_800_000_000;
  assert.doesNotThrow(() => requireRecentLogin(req(now - 60), now, 600));
  assert.throws(() => requireRecentLogin(req(now - 601), now, 600), /confirm your password/);
  assert.throws(() => requireRecentLogin(req(), now, 600), /confirm your password/);
});

test("Alex's prompt guards against dependence and states its limits", () => {
  const p = buildSystemPrompt(
    { summary: null, memories: [], dailyNotes: [], todayLine: null },
    { crisis: false, userName: null, localTime: null },
  );
  assert.match(p, /never the only one/);
  assert.match(p, /Don't foster dependence/);
  assert.match(p, /can't contact anyone/);
  assert.match(p, /You are an AI/);
  assert.match(p, /Never diagnose/);
});

test("provider errors are logged by code, never by body text", () => {
  const body = {
    error: {
      message: "Failed to generate JSON. See failed_generation for more details.",
      type: "invalid_request_error",
      code: "json_validate_failed",
      failed_generation: "{\"overview\": \"You wrote about feeling alone...\"}",
    },
  };
  assert.equal(errorCodeFrom(body), "json_validate_failed");
  assert.equal(errorCodeFrom({ error: { type: "rate_limit_exceeded" } }), "rate_limit_exceeded");
  assert.equal(errorCodeFrom({ error: { code: "I feel alone today" } }), null);
  assert.equal(errorCodeFrom("plain text"), null);
  assert.equal(errorCodeFrom(null), null);
});

/** A minimal analysis as the model should return it. */
function analysisWith(reflection: unknown) {
  return {
    hasMeaningfulContent: true,
    overview: "The user described a tiring day at work and felt low by the evening.",
    moodSummary: { recordedMoods: [{ label: "low", score: 2, note: "" }], averageScore: 2, trajectory: "declining" },
    riskFlags: { selfHarmOrCrisisMentioned: false, notes: "" },
    reflection,
  };
}

const youReflection = {
  assessment: "Today you seem to have carried a lot of tiredness, and by the evening your mood had dropped to low.",
  patterns: "Your entries started hopeful in the morning and grew heavier as the workday went on.",
  interpretation: "This may suggest you have been running on less rest than you need lately.",
  insight: "You still made time to write tonight, which says something about how much you want to understand what you feel.",
  guidance: "Before tomorrow starts, it might help to pick one small thing you can take off your plate and give yourself permission to let it go.",
};

test("the daily reflection must speak to the person as you", () => {
  const ok = DailyAnalysisSchema.safeParse(analysisWith(youReflection));
  assert.equal(ok.success, true);
  assert.equal(ok.success && ok.data.overview.startsWith("The user"), true, "the private overview stays third person");

  const thirdPerson = DailyAnalysisSchema.safeParse(
    analysisWith({ ...youReflection, assessment: "The user experienced sadness and frustration throughout the day." }),
  );
  assert.equal(thirdPerson.success, false);
  const issue = thirdPerson.success ? "" : thirdPerson.error.issues.map((i) => `${i.path.join(".")}: ${i.message}`).join("; ");
  // This message is what the model is sent back to fix its reply.
  assert.match(issue, /reflection\.assessment: speak to the person directly as "you"/);

  const noYou = DailyAnalysisSchema.safeParse(
    analysisWith({ ...youReflection, guidance: "Rest is important after days like this." }),
  );
  assert.equal(noYou.success, false);

  assert.equal(DailyAnalysisSchema.safeParse(analysisWith(undefined)).success, false, "reflection is required");
});

test("a thin day may leave reflection parts empty instead of inventing them", () => {
  const thin = DailyAnalysisSchema.safeParse(
    analysisWith({
      assessment: "You logged that you felt okay today, but there isn't enough here for me to say much more about your day.",
      patterns: null,
      interpretation: null,
      insight: null,
      guidance: "If you feel like it, a few lines about what made today feel okay could help you notice what supports you.",
    }),
  );
  assert.equal(thin.success, true);
  const parts = thin.success ? REFLECTION_PARTS.map((k) => thin.data.reflection[k]).filter(Boolean) : [];
  assert.equal(parts.length, 2);
  assert.equal(
    DailyAnalysisSchema.safeParse(analysisWith({ ...youReflection, guidance: null })).success,
    false,
    "assessment and guidance are always there",
  );
});

test("the analysis prompt asks for a second-person reflection grounded in the day", () => {
  const p = ANALYSIS_SYSTEM_PROMPT;
  assert.match(p, /Second person throughout/);
  assert.match(p, /Never call them "the user"/);
  assert.match(p, /never diagnose/);
  assert.match(p, /Do not force positivity/);
  assert.match(p, /isn't enough to say much/);
  assert.match(p, /crisis line or local emergency services/);
  assert.match(p, /never present an earlier day's events/);
  for (const part of REFLECTION_PARTS) assert.match(p, new RegExp(`"${part}"`));
  assert.doesNotMatch(p, /you never address the user/);
});

test("clip keeps nothing once there is no room left", () => {
  assert.equal(clip("a long journal entry", 0), "");
  assert.equal(clip("a long journal entry", -5), "");
  assert.equal(clip("a long journal entry", 6), "a lon…");
  assert.equal(clip("  short  ", 20), "short");
});
