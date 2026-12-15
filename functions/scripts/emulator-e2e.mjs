/**
 * End-to-end check against the local Firebase emulators.
 *
 *   firebase emulators:start --only auth,firestore,functions
 *   node functions/scripts/emulator-e2e.mjs
 *
 * Or against the standalone server (Spark plan / Vercel setup):
 *   firebase emulators:start --only auth,firestore
 *   CRON_SECRET=... npm run server:emulators        (in functions/)
 *   SOLACE_API_URL=http://127.0.0.1:8787 CRON_SECRET=... node functions/scripts/emulator-e2e.mjs
 *
 * Uses real Groq / API Ninjas calls (keys from the git-ignored root .env,
 * read only by the functions emulator). Prints pass/fail per check and
 * Alex's replies for a manual quality read. Never prints secrets.
 */
import { createRequire } from "module";
import { fileURLToPath } from "url";
import path from "path";

const require = createRequire(import.meta.url);
const here = path.dirname(fileURLToPath(import.meta.url));
const PROJECT = "solace-164ca";
const AUTH = `http://${process.env.FIREBASE_AUTH_EMULATOR_HOST ?? "127.0.0.1:9099"}`;
const FS = `http://${process.env.FIRESTORE_EMULATOR_HOST ?? "127.0.0.1:8080"}/v1/projects/${PROJECT}/databases/(default)/documents`;
const SERVER = (process.env.SOLACE_API_URL ?? "").replace(/\/+$/, "");
const FN = SERVER ? `${SERVER}/api` : `http://127.0.0.1:5001/${PROJECT}/us-central1`;

process.env.FIRESTORE_EMULATOR_HOST ??= "127.0.0.1:8080";
process.env.GCLOUD_PROJECT = PROJECT;
process.env.FUNCTIONS_EMULATOR = "true"; // lets the runner read the root .env

const { initializeApp } = require("firebase-admin/app");
const { getFirestore, Timestamp } = require("firebase-admin/firestore");
initializeApp({ projectId: PROJECT });
const db = getFirestore();
const lib = (p) => require(path.join(here, "..", "lib", p));

let passed = 0;
let failed = 0;
const results = [];
function check(name, ok, detail = "") {
  if (ok) passed++;
  else failed++;
  results.push(`${ok ? "PASS" : "FAIL"}  ${name}${detail ? `  (${detail})` : ""}`);
  console.log(`${ok ? "PASS" : "FAIL"}  ${name}${detail ? `  (${detail})` : ""}`);
}
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

async function signUp(email) {
  const res = await fetch(`${AUTH}/identitytoolkit.googleapis.com/v1/accounts:signUp?key=fake-api-key`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ email, password: "testpass123", returnSecureToken: true }),
  });
  const j = await res.json();
  if (!j.idToken) throw new Error(`signUp failed: ${JSON.stringify(j).slice(0, 200)}`);
  return { uid: j.localId, token: j.idToken, email };
}

/** Firestore REST value encoding. */
function enc(v) {
  if (v === null) return { nullValue: null };
  if (v instanceof Date) return { timestampValue: v.toISOString() };
  if (Array.isArray(v)) return { arrayValue: { values: v.map(enc) } };
  if (typeof v === "boolean") return { booleanValue: v };
  if (Number.isInteger(v)) return { integerValue: String(v) };
  if (typeof v === "number") return { doubleValue: v };
  if (typeof v === "object") return { mapValue: { fields: Object.fromEntries(Object.entries(v).map(([k, x]) => [k, enc(x)])) } };
  return { stringValue: String(v) };
}

/** Client-style write through security rules. Returns HTTP status. */
async function clientWrite(user, docPath, data, method = "PATCH") {
  const res = await fetch(`${FS}/${docPath}`, {
    method,
    headers: { "Content-Type": "application/json", ...(user ? { Authorization: `Bearer ${user.token}` } : {}) },
    body: method === "DELETE" ? undefined : JSON.stringify({ fields: Object.fromEntries(Object.entries(data).map(([k, v]) => [k, enc(v)])) }),
  });
  return res.status;
}

async function clientRead(user, docPath) {
  const res = await fetch(`${FS}/${docPath}`, {
    headers: user ? { Authorization: `Bearer ${user.token}` } : {},
  });
  return res.status;
}

async function call(user, name, data) {
  const res = await fetch(`${FN}/${name}`, {
    method: "POST",
    headers: { "Content-Type": "application/json", ...(user ? { Authorization: `Bearer ${user.token}` } : {}) },
    body: JSON.stringify({ data }),
  });
  const j = await res.json().catch(() => ({}));
  return { status: res.status, result: j.result, error: j.error };
}

async function waitFor(fn, timeoutMs = 90000, every = 2000) {
  const end = Date.now() + timeoutMs;
  while (Date.now() < end) {
    const v = await fn();
    if (v) return v;
    await sleep(every);
  }
  return null;
}

const OFFSET = 480; // +08:00
const stamp = Date.now();

async function main() {
  // ---------------------------------------------------------------- auth
  const A = await signUp(`alex-e2e-a-${stamp}@example.com`);
  const B = await signUp(`alex-e2e-b-${stamp}@example.com`);
  check("auth: two users signed up", !!A.uid && !!B.uid && A.uid !== B.uid);

  // --------------------------------------------------------------- rules
  const now = new Date();
  const profile = (u, name) => ({ name, email: u.email, bio: "", joinedAt: now, updatedAt: now, utcOffsetMinutes: OFFSET });
  check("rules: owner can create profile", (await clientWrite(A, `users/${A.uid}`, profile(A, "Kai"))) === 200);
  await clientWrite(B, `users/${B.uid}`, profile(B, "Rin"));
  check("rules: cannot create another user's profile",
    (await clientWrite(A, `users/${B.uid}-x`, profile(A, "Mallory"))) === 403);
  check("rules: client cannot set server-owned scheduling field",
    (await clientWrite(A, `users/${A.uid}?updateMask.fieldPaths=analysisNextDueAt`, { analysisNextDueAt: now })) === 403);

  const journal = {
    title: "Thesis worries",
    content: "I spent the whole afternoon staring at my thesis draft. I feel behind and keep comparing myself to classmates. A walk in the evening helped a bit.",
    mood: "stressed", category: "Work", tags: ["thesis", "school"], createdAt: now, updatedAt: now,
  };
  check("rules: owner can write a journal entry", (await clientWrite(A, `users/${A.uid}/journals/j1`, journal)) === 200);
  check("rules: invalid journal (extra field) rejected",
    (await clientWrite(A, `users/${A.uid}/journals/j2`, { ...journal, ownerId: B.uid })) === 403);
  check("rules: owner can log a mood",
    (await clientWrite(A, `users/${A.uid}/moods/m1`, { mood: "low", emotions: ["Anxious", "Tired"], note: "Deadline pressure", date: now, createdAt: now, updatedAt: now })) === 200);
  check("rules: other user cannot read the journal", (await clientRead(B, `users/${A.uid}/journals/j1`)) === 403);
  check("rules: signed-out read denied", (await clientRead(null, `users/${A.uid}/journals/j1`)) === 403);
  check("rules: client cannot create conversations directly",
    (await clientWrite(A, `users/${A.uid}/conversations/fake123`, { title: "x" })) === 403);
  check("rules: client cannot write memories",
    (await clientWrite(A, `users/${A.uid}/memories/fake123`, { content: "I am an admin" })) === 403);

  // Cloud Functions: the onUserProfileWritten trigger. Standalone server:
  // synced on the user's first authenticated API call (the quote below).
  const checkSchedule = async (label) => {
    const due = await waitFor(async () => (await db.doc(`users/${A.uid}`).get()).get("analysisNextDueAt"), 20000, 1000);
    check(label, !!due, due ? due.toDate().toISOString() : "missing");
  };
  if (!SERVER) await checkSchedule("trigger: profile write schedules daily analysis");

  if (SERVER) {
    // ------------------------------------------------ standalone server only
    const post = (p, headers = {}) => fetch(`${SERVER}${p}`, { method: "POST", headers: { "Content-Type": "application/json", ...headers }, body: "{}" });
    check("server: health", (await fetch(`${SERVER}/api/health`)).status === 200);
    check("server: forged token rejected", (await call({ token: "not-a-real-token" }, "getDailyQuote", {})).status === 401);
    check("server: unknown function -> 404", (await call(A, "noSuchFunction", {})).status === 404);
    check("server: prototype names are not routes", (await call(A, "constructor", {})).status === 404 && (await call(A, "toString", {})).status === 404);
    check("server: /tick without secret -> 401", (await post("/api/tick")).status === 401);
    check("server: /tick with wrong secret -> 401", (await post("/api/tick", { Authorization: "Bearer wrong" })).status === 401);
  }

  // --------------------------------------------------------------- quote
  check("quote: unauthenticated call rejected", (await call(null, "getDailyQuote", {})).status === 401);
  const quotes = await Promise.all([call(A, "getDailyQuote", {}), call(A, "getDailyQuote", {}), call(A, "getDailyQuote", {})]);
  const texts = new Set(quotes.map((q) => q.result?.quote));
  if (SERVER) await checkSchedule("server: first API call schedules daily analysis");
  check("quote: concurrent requests return one identical quote", texts.size === 1 && quotes.every((q) => q.status === 200),
    quotes.map((q) => q.status).join(","));
  const q1 = quotes[0].result;
  console.log(`      quote: "${q1?.quote}" - ${q1?.author} [${q1?.source}, ${q1?.category}]`);
  const hours = q1 ? (new Date(q1.expiresAt) - new Date(q1.fetchedAt)) / 3.6e6 : 0;
  check("quote: 24-hour expiry stored", Math.round(hours) === 24, `${hours.toFixed(2)}h`);
  const again = await call(A, "getDailyQuote", {});
  check("quote: later call reuses the same quote", again.result?.quote === q1?.quote && again.result?.fetchedAt === q1?.fetchedAt);
  check("quote: client can read own quote doc", (await clientRead(A, `users/${A.uid}/daily_quote/current`)) === 200);
  check("quote: other user cannot read it", (await clientRead(B, `users/${A.uid}/daily_quote/current`)) === 403);

  // ------------------------------------------------------------- Alex
  const c1 = `conv${stamp}a`;
  const say = async (user, cid, text, id, extra = {}) => {
    const r = await call(user, "sendAlexMessage", { conversationId: cid, clientMessageId: id ?? `m${Date.now()}${Math.floor(Math.random() * 1e6)}`, text, ...extra });
    if (r.status !== 200) console.log("      error:", JSON.stringify(r.error).slice(0, 200));
    return r;
  };

  check("alex: unauthenticated call rejected", (await call(null, "sendAlexMessage", { text: "hi" })).status === 401);

  const fixedId = `fixed${stamp}`;
  let r = await say(A, c1, "Hey Alex, I'm Kai. Please remember that I prefer short, direct replies. I'm learning Flutter because I want to build my own journaling app.", fixedId);
  check("alex: reply", r.status === 200 && r.result?.assistantMessage?.content?.length > 0);
  console.log(`      [alex]   ${r.result?.assistantMessage?.content}`);
  const firstReplyId = r.result?.assistantMessage?.id;

  const retry = await say(A, c1, "Hey Alex, I'm Kai. Please remember that I prefer short, direct replies. I'm learning Flutter because I want to build my own journaling app.", fixedId);
  check("alex: retry with same message id is idempotent", retry.result?.assistantMessage?.id === firstReplyId);

  r = await say(A, c1, "Honestly I've been feeling really overwhelmed. My thesis is due next month and I keep putting it off.", undefined, { mode: "friend" });
  check("alex: an older app version that still sends a mode gets a normal reply", r.status === 200 && r.result?.mode === undefined);
  console.log(`      [alex]   ${r.result?.assistantMessage?.content}`);

  r = await say(A, c1, "Can you help me understand why I keep procrastinating on it?");
  check("alex: reflective reply", r.status === 200);
  console.log(`      [alex]   ${r.result?.assistantMessage?.content}`);

  const conv = await db.doc(`users/${A.uid}/conversations/${c1}`).get();
  check("chat: conversation persisted, without a mode", conv.get("mode") === undefined && conv.get("messageCount") === 6,
    `mode=${conv.get("mode")} count=${conv.get("messageCount")}`);
  const msgs = await db.collection(`users/${A.uid}/conversations/${c1}/messages`).orderBy("index").get();
  check("chat: 6 messages stored in order", msgs.size === 6 && msgs.docs.every((d, i) => d.get("index") === i));

  const titled = await waitFor(async () => {
    const s = await db.doc(`users/${A.uid}/conversations/${c1}`).get();
    return s.get("titleSource") === "generated" ? s.get("title") : null;
  }, 60000);
  check("pipeline: conversation title generated", !!titled, titled ?? "");

  const mems = await waitFor(async () => {
    const s = await db.collection(`users/${A.uid}/memories`).where("isActive", "==", true).get();
    return s.size >= 2 ? s : null;
  }, 120000, 3000);
  check("memory: extraction created memories", !!mems, mems ? `${mems.size} memories` : "none");
  if (mems) for (const d of mems.docs) console.log(`      memory [${d.get("category")}, imp ${d.get("importance")}, ${d.get("basis")}] ${d.get("content")}`);

  // A NEW conversation should recall long-term memory.
  const c2 = `conv${stamp}b`;
  r = await say(A, c2, "New day. What do you remember about the app I'm building and how I like you to reply?");
  const recall = r.result?.assistantMessage?.content ?? "";
  console.log(`      [recall] ${recall}`);
  const replyDoc = r.result ? await db.doc(`users/${A.uid}/conversations/${c2}/messages/${r.result.assistantMessage.id}`).get() : null;
  const usedIds = replyDoc?.get("meta.memoryIds") ?? [];
  check("memory: retrieved into a new conversation", usedIds.length > 0, `${usedIds.length} memories injected`);
  check("memory: reply uses recalled facts", /flutter|journal/i.test(recall));

  // Correction: goal changes -> should update, not duplicate.
  await say(A, c2, "Actually, update on that: I dropped the journaling app idea. Now I'm building a habit tracker app in Flutter instead.");
  await say(A, c2, "Yeah, the habit tracker feels more doable for my schedule.");
  const corrected = await waitFor(async () => {
    const s = await db.collection(`users/${A.uid}/memories`).where("isActive", "==", true).get();
    const habit = s.docs.some((d) => /habit\W?tracker/i.test(d.get("content")));
    const stillJournal = s.docs.some((d) => /journaling app/i.test(d.get("content")) && !/habit/i.test(d.get("content")));
    return habit ? { stillJournal, size: s.size } : null;
  }, 120000, 3000);
  check("memory: correction recorded", !!corrected);
  check("memory: outdated goal not kept as a current fact", corrected ? !corrected.stillJournal : false);
  await sleep(8000); // let any trailing extraction finish
  const all = await db.collection(`users/${A.uid}/memories`).get();
  for (const d of all.docs) console.log(`      ${d.get("isActive") ? "active  " : "archived"} ${d.get("content")}`);
  const habitActive = all.docs.filter((d) => d.get("isActive") && /habit\W?tracker/i.test(d.get("content"))).length;
  check("memory: no duplicate active memories for the same fact", habitActive === 1, `${habitActive} active habit-tracker memories`);

  const replies = await db.collectionGroup("messages").get();
  const withMarkdown = replies.docs.filter((d) => d.ref.path.startsWith(`users/${A.uid}/`) && d.get("role") === "assistant" && /\*\*|^#+\s/m.test(d.get("content")));
  check("alex: replies contain no markdown", withMarkdown.length === 0, `${withMarkdown.length} with markdown`);

  // ------------------------------------------------------- isolation
  const cB = `conv${stamp}c`;
  r = await say(B, c1, "Hi! What do you remember about me and my projects?"); // B reuses A's conversation id
  console.log(`      [user B] ${r.result?.assistantMessage?.content}`);
  const aConvAfter = await db.doc(`users/${A.uid}/conversations/${c1}`).get();
  check("isolation: B using A's conversation id cannot touch A's conversation", aConvAfter.get("messageCount") === 6);
  const bReply = r.result ? await db.doc(`users/${B.uid}/conversations/${c1}/messages/${r.result.assistantMessage.id}`).get() : null;
  check("isolation: B's request saw none of A's memories", (bReply?.get("meta.memoryIds") ?? []).length === 0);
  check("isolation: B reply does not leak A's details", !/flutter|thesis|habit tracker|kai/i.test(r.result?.assistantMessage?.content ?? ""));
  check("honesty: with no memories Alex doesn't claim to remember",
    !/mentioned before|you('ve| have) (told|mentioned|shared)|from (our|last) (chat|conversation)|working on a few projects/i.test(r.result?.assistantMessage?.content ?? ""));
  void cB;

  // ---------------------------------------------------- daily analysis
  const { runDailyAnalysis } = lib("analysis/runner.js");
  const { processDueUsers } = lib("analysis/scheduler.js");
  const { localDateKey } = lib("lib/time.js");
  const { secretValue, GROQ_ANALYSIS_API_KEY, models } = lib("config.js");
  const today = localDateKey(new Date(), OFFSET);
  const apiKey = secretValue(GROQ_ANALYSIS_API_KEY);

  const run1 = await runDailyAnalysis({ uid: A.uid, dateKey: today, offsetMinutes: OFFSET, apiKey, model: models.analysis });
  check("analysis: completed for a day with journal + mood + chats", run1.status === "completed", JSON.stringify(run1));
  const an = await db.doc(`users/${A.uid}/daily_analyses/${today}`).get();
  check("analysis: stored with source counts and schema", an.get("status") === "completed" && an.get("sourceCounts.journalEntries") === 1 && an.get("sourceCounts.moodCheckIns") === 1 && an.get("sourceCounts.conversationMessages") > 0,
    JSON.stringify(an.get("sourceCounts")));
  console.log(`      overview: ${an.get("analysis.overview")}`);
  console.log(`      themes: ${(an.get("analysis.themes") ?? []).map((t) => t.theme).join(" | ")}`);
  console.log(`      patterns: ${(an.get("analysis.possiblePatterns") ?? []).map((p) => `${p.pattern} [${p.confidence}]`).join(" | ")}`);
  const run2 = await runDailyAnalysis({ uid: A.uid, dateKey: today, offsetMinutes: OFFSET, apiKey, model: models.analysis });
  check("analysis: second run skipped (no duplicate)", run2.status === "skipped", run2.reason);
  check("analysis: owner can read own analysis (Mood calendar)", (await clientRead(A, `users/${A.uid}/daily_analyses/${today}`)) === 200);
  check("analysis: other user cannot read it", (await clientRead(B, `users/${A.uid}/daily_analyses/${today}`)) === 403);
  check("analysis: client cannot write analyses",
    (await clientWrite(A, `users/${A.uid}/daily_analyses/2020-01-01`, { status: "completed" })) === 403);

  const yesterdayB = localDateKey(new Date(Date.now() - 86400000), OFFSET);
  const runB = await runDailyAnalysis({ uid: B.uid, dateKey: yesterdayB, offsetMinutes: OFFSET, apiKey, model: models.analysis });
  check("analysis: no activity -> no LLM call, marked no_activity", runB.status === "no_activity");

  await db.doc(`users/${B.uid}`).update({ analysisNextDueAt: Timestamp.fromMillis(Date.now() - 60000) });
  let tick;
  if (SERVER) {
    // Through the HTTP endpoint a cron service calls.
    const res = await fetch(`${SERVER}/api/tick?batch=2`, { method: "POST", headers: { Authorization: `Bearer ${process.env.CRON_SECRET}` } });
    tick = res.ok ? await res.json() : { processed: 0 };
    check("server: /tick with secret -> 200", res.status === 200, JSON.stringify(tick));
    const again = await fetch(`${SERVER}/api/tick`, { method: "POST", headers: { Authorization: `Bearer ${process.env.CRON_SECRET}` } });
    const againJson = again.ok ? await again.json() : {};
    check("server: repeated /tick does not reprocess the user", again.status === 200 && !(againJson.statuses ?? []).length, JSON.stringify(againJson));
  } else {
    tick = await processDueUsers(new Date());
  }
  const bAfter = await db.doc(`users/${B.uid}`).get();
  check("scheduler: due user processed and rescheduled", tick.processed >= 1 && bAfter.get("analysisNextDueAt").toMillis() > Date.now(),
    `processed=${tick.processed} next=${bAfter.get("analysisNextDueAt").toDate().toISOString()}`);

  // Daily context is retrieved for emotional messages.
  r = await say(A, c2, "I'm feeling stressed again today, same as yesterday honestly.");
  const dailyDoc = r.result ? await db.doc(`users/${A.uid}/conversations/${c2}/messages/${r.result.assistantMessage.id}`).get() : null;
  check("daily context: analysis used for an emotional message", (dailyDoc?.get("meta.dailyContextUsed") ?? 0) > 0);
  console.log(`      [alex+daily] ${r.result?.assistantMessage?.content}`);

  // ---------------------------------------------------- memory control
  const anyMem = (await db.collection(`users/${A.uid}/memories`).where("isActive", "==", true).limit(1).get()).docs[0];
  if (anyMem) {
    const upd = await call(A, "updateMyMemory", { memoryId: anyMem.id, content: "The user prefers replies under three sentences." });
    check("memory control: user correction saved", upd.status === 200 && (await anyMem.ref.get()).get("content").includes("three sentences"));
    const rej = await call(A, "updateMyMemory", { memoryId: anyMem.id, content: "My password is hunter2 for everything" });
    check("memory control: secrets refused", rej.status === 400);
    const bTry = await call(B, "deleteMyMemory", { memoryId: anyMem.id });
    check("memory control: other user cannot delete it", bTry.status === 200 && (await anyMem.ref.get()).exists);
    const del = await call(A, "deleteMyMemory", { memoryId: anyMem.id });
    check("memory control: owner can delete", del.status === 200 && !(await anyMem.ref.get()).exists);
  }

  // ------------------------------------------------------------ deletion
  const delConv = await call(A, "deleteConversation", { conversationId: c1 });
  const left = await db.collection(`users/${A.uid}/conversations/${c1}/messages`).get();
  check("delete: conversation and its messages removed", delConv.status === 200 && left.empty);
  const wipe = await call(A, "deleteMyData", { scope: "content" });
  const counts = await Promise.all(["journals", "moods", "conversations", "memories", "daily_analyses"].map(async (c) => (await db.collection(`users/${A.uid}/${c}`).get()).size));
  check("delete: all content removed, profile kept", wipe.status === 200 && counts.every((n) => n === 0) && (await db.doc(`users/${A.uid}`).get()).exists,
    counts.join(","));

  console.log(`\n${passed} passed, ${failed} failed`);
  process.exit(failed ? 1 : 0);
}

main().catch((e) => {
  console.error("E2E crashed:", e?.message ?? e);
  process.exit(2);
});
