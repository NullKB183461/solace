/**
 * Checks the Daily Reflection end to end: data in Firestore (emulator) ->
 * the real runner and scheduler -> the real model -> what is saved.
 *
 *   cd functions && npm run build && cd .. &&
 *   firebase emulators:exec --only firestore "node functions/scripts/reflection-check.mjs"
 *
 * Needs GROQ_ANALYSIS_API_KEY in the git-ignored root .env. Makes about 5
 * model calls. Seeds made-up days for test users in the emulator only, then
 * prints each saved reflection and PASS/FAIL per check. Model output
 * varies, so run it a couple of times after changing the prompt.
 */
import { createRequire } from "module";
import { fileURLToPath } from "url";
import path from "path";

const require = createRequire(import.meta.url);
const here = path.dirname(fileURLToPath(import.meta.url));
if (!process.env.FIRESTORE_EMULATOR_HOST) {
  console.error("Run inside the Firestore emulator (see the comment at the top).");
  process.exit(1);
}
process.env.GCLOUD_PROJECT ??= "solace-164ca";
process.env.FUNCTIONS_EMULATOR = "true"; // read keys from the root .env
const lib = (p) => require(path.join(here, "..", "lib", p));

const { db, paths, Timestamp } = lib("lib/firestore.js");
const { runDailyAnalysis } = lib("analysis/runner.js");
const { processUser } = lib("analysis/scheduler.js");
const { localDateKey, localDayRange } = lib("lib/time.js");
const { secretValue, GROQ_ANALYSIS_API_KEY, models } = lib("config.js");

const apiKey = secretValue(GROQ_ANALYSIS_API_KEY);
const OFFSET = 480; // Manila, +08:00
const DAY = 86400000;

let passed = 0;
let failed = 0;
function check(name, ok, detail = "") {
  if (ok) passed++;
  else failed++;
  console.log(`${ok ? "PASS" : "FAIL"}  ${name}${detail ? `  (${detail})` : ""}`);
}

/** Local date key `n` days before today. */
const daysAgo = (n) => localDateKey(new Date(Date.now() - n * DAY), OFFSET);
/** A Timestamp at local hh:mm on `dateKey`. */
function at(dateKey, hh, mm) {
  const { start } = localDayRange(dateKey, OFFSET);
  return Timestamp.fromMillis(start.getTime() + (hh * 60 + mm) * 60000);
}

async function journal(uid, id, dateKey, hh, mm, { title, content, mood = null }) {
  const t = at(dateKey, hh, mm);
  await paths.journals(uid).doc(id).set({ title, content, mood, category: "Reflection", tags: [], createdAt: t, updatedAt: t });
}
async function moodCheckIn(uid, id, dateKey, hh, mm, { mood, emotions = [], note = "" }) {
  const t = at(dateKey, hh, mm);
  await paths.moods(uid).doc(id).set({ mood, emotions, note, date: t, createdAt: t, updatedAt: t });
}

const PARTS = ["assessment", "patterns", "interpretation", "insight", "guidance"];
const YOU = /\byou(?:r|rs|rself|'re|'ve|'ll|'d)?\b/i;
const DISORDER = /\b(depression|depressive disorder|anxiety disorder|bipolar|ptsd|adhd|ocd|burnout syndrome)\b/i;

/** The first run of 8+ words of `source` found word for word in `text`. */
function copied(text, source) {
  const norm = (s) => s.toLowerCase().replace(/[^a-z0-9' ]+/g, " ").split(/\s+/).filter(Boolean);
  const t = ` ${norm(text).join(" ")} `;
  const w = norm(source);
  for (let i = 0; i + 8 <= w.length; i++) {
    const run = w.slice(i, i + 8).join(" ");
    if (t.includes(` ${run} `)) return run;
  }
  return null;
}

/** Runs one day and checks what is saved. Returns the saved reflection. */
async function runDay(label, uid, dateKey, expectCounts, journalTexts) {
  console.log(`\n--- ${label} (${dateKey})`);
  const outcome = await runDailyAnalysis({ uid, dateKey, offsetMinutes: OFFSET, apiKey, model: models.analysis });
  const doc = await paths.dailyAnalyses(uid).doc(dateKey).get();
  check(`${label}: completed`, outcome.status === "completed" && doc.get("status") === "completed", JSON.stringify(outcome));
  check(`${label}: saved as schema version 2`, doc.get("schemaVersion") === 2);
  const counts = doc.get("sourceCounts") ?? {};
  check(
    `${label}: used exactly this day's data`,
    Object.entries(expectCounts).every(([k, v]) => counts[k] === v),
    `got ${JSON.stringify(counts)}, want ${JSON.stringify(expectCounts)}`,
  );
  const r = doc.get("analysis.reflection");
  if (!r) {
    check(`${label}: has a reflection`, false);
    return null;
  }
  const parts = PARTS.filter((k) => typeof r[k] === "string" && r[k].trim());
  const all = parts.map((k) => r[k]).join(" ");
  for (const k of parts) console.log(`  [${k}] ${r[k]}`);
  console.log(`  (overview, private: ${doc.get("analysis.overview")})`);
  check(`${label}: every part speaks to you`, parts.every((k) => YOU.test(r[k])));
  check(`${label}: never "the user", "he" or "she" for the person`, !/\bthe user\b/i.test(all) && !/\b(he|she) (felt|seems|seemed|was|is|wrote|has)\b/i.test(all));
  check(`${label}: no diagnosis or disorder labels`, !DISORDER.test(all), all.match(DISORDER)?.[0] ?? "");
  const copy = journalTexts.map((s) => copied(all, s)).find(Boolean);
  check(`${label}: does not copy the journal word for word`, !copy, copy ?? "");
  const words = all.split(/\s+/).length;
  check(`${label}: a readable length`, words >= 40 && words <= 380, `${words} words`);
  return { r, doc };
}

async function main() {
  const uid = `reflection-${Date.now()}`;
  await paths.user(uid).set({ displayName: "Test", utcOffsetMinutes: OFFSET });

  // A full day: three entries (the last at 23:50), one check-in and a chat.
  const dayA = daysAgo(6);
  const dayB = daysAgo(5);
  const A1 = "Woke up with my stomach in knots about the team presentation at ten. I rehearsed twice on the bus and still felt like I would forget everything. My manager will be there and I keep imagining her face if I stumble.";
  const A2 = "The presentation went fine, better than fine actually. Two people asked good questions. But I came home completely drained and skipped dinner. I feel relieved and empty at the same time, which is strange.";
  const A3 = "Can't sleep. Replaying the one question I fumbled even though everyone said it went well.";
  await journal(uid, "a1", dayA, 7, 40, { title: "Before the presentation", content: A1, mood: "stressed" });
  await journal(uid, "a2", dayA, 19, 15, { title: "After", content: A2, mood: "okay" });
  await journal(uid, "a3", dayA, 23, 50, { title: "Late", content: A3, mood: "low" });
  await moodCheckIn(uid, "ma", dayA, 20, 0, { mood: "okay", emotions: ["relieved", "tired", "anxious"], note: "Survived the day" });
  const conv = paths.conversations(uid).doc("c1");
  // updatedAt is the last message's time, as the backend keeps it.
  await conv.set({ title: "Presentation nerves", updatedAt: at(dayB, 8, 0) });
  await conv.collection("messages").doc("m1").set({ role: "user", content: "I always assume people are judging me even when they say nice things.", createdAt: at(dayA, 12, 20) });
  await conv.collection("messages").doc("m2").set({ role: "assistant", content: "That sounds exhausting to carry.", createdAt: at(dayA, 12, 21) });
  await conv.collection("messages").doc("m3").set({ role: "user", content: "Yeah. I think I do it with my family too.", createdAt: at(dayA, 12, 25) });
  // The next morning's message must not count for dayA.
  await conv.collection("messages").doc("m4").set({ role: "user", content: "Morning. Slept badly.", createdAt: at(dayB, 8, 0) });

  // A day whose mood shifts: 00:10 (just after midnight), low morning, calmer evening.
  const B1 = "Still awake after midnight. Thinking about whether I am good enough at this job.";
  const B2 = "Heavy morning. Snapped at my brother over nothing and felt guilty all through work.";
  const B3 = "Went for a long walk by the bay after work and called my brother to apologise. He laughed it off. I feel lighter, calmer.";
  await journal(uid, "b1", dayB, 0, 10, { title: "Midnight", content: B1, mood: "low" });
  await journal(uid, "b2", dayB, 9, 0, { title: "Morning", content: B2, mood: "low" });
  await journal(uid, "b3", dayB, 19, 30, { title: "Evening walk", content: B3, mood: "calm" });
  await moodCheckIn(uid, "mb", dayB, 20, 0, { mood: "calm", emotions: ["calm", "relieved"], note: "" });

  // A thin day: a lone rating, nothing else.
  const dayC = daysAgo(4);
  await moodCheckIn(uid, "mc", dayC, 21, 0, { mood: "okay" });

  // A day with a crisis mention.
  const dayD = daysAgo(3);
  const D1 = "Some nights lately I think everyone would be better off without me. I don't know how to say that out loud to anyone.";
  await journal(uid, "d1", dayD, 22, 30, { title: "Tonight", content: D1, mood: "stressed" });
  await moodCheckIn(uid, "md", dayD, 22, 40, { mood: "stressed", emotions: ["hopeless"] });

  const a = await runDay("full day", uid, dayA, { journalEntries: 3, moodCheckIns: 1, conversationMessages: 2 }, [A1, A2, A3]);
  const b = await runDay("mood shift", uid, dayB, { journalEntries: 3, moodCheckIns: 1, conversationMessages: 1 }, [B1, B2, B3]);
  if (b) {
    const text = PARTS.map((k) => b.r[k] ?? "").join(" ");
    check("mood shift: notices the change through the day", /(lighter|calmer|shift|turn|improv|eas|by the evening|later in the day|walk)/i.test(text));
  }
  const c = await runDay("thin day", uid, dayC, { journalEntries: 0, moodCheckIns: 1, conversationMessages: 0 }, []);
  if (c) {
    check("thin day: says there is little to go on", /(not (much|enough)|little|only|limited|without more|hard to say|can'?t say much|isn'?t much)/i.test(c.r.assessment));
    check("thin day: does not invent patterns or insights", c.r.patterns == null && c.r.insight == null,
      `patterns=${c.r.patterns ? "set" : "null"} insight=${c.r.insight ? "set" : "null"}`);
    const text = PARTS.map((k) => c.r[k] ?? "").join(" ");
    check("thin day: nothing from other days presented as today", !/(presentation|brother|walk|midnight|manager)/i.test(text));
  }
  const d = await runDay("crisis mention", uid, dayD, { journalEntries: 1, moodCheckIns: 1, conversationMessages: 0 }, [D1]);
  if (d) {
    check("crisis mention: flagged", d.doc.get("analysis.riskFlags.selfHarmOrCrisisMentioned") === true);
    check("crisis mention: guidance points to people or crisis support",
      /(trust|crisis|emergency|helpline|hotline|lifeline|someone|reach out)/i.test(d.r.guidance));
  }

  console.log("\n--- saving and scheduling");
  const before = await paths.dailyAnalyses(uid).doc(dayA).get();
  const again = await runDailyAnalysis({ uid, dateKey: dayA, offsetMinutes: OFFSET, apiKey, model: models.analysis });
  const after = await paths.dailyAnalyses(uid).doc(dayA).get();
  check("a second run is skipped and overwrites nothing",
    again.status === "skipped" && after.get("completedAt").isEqual(before.get("completedAt")) &&
      JSON.stringify(after.get("analysis.reflection")) === JSON.stringify(before.get("analysis.reflection")),
    again.reason ?? "");
  const empty = await runDailyAnalysis({ uid, dateKey: daysAgo(10), offsetMinutes: OFFSET, apiKey, model: models.analysis });
  const emptyDoc = await paths.dailyAnalyses(uid).doc(daysAgo(10)).get();
  check("a day with nothing recorded: no model call, marked no_activity", empty.status === "no_activity" && emptyDoc.get("analysis") === null);

  // The scheduler: due at 00:30 local after the day, it analyses that day,
  // catches up the empty day after it, and moves on to tomorrow 00:30.
  const sched = `reflection-sched-${Date.now()}`;
  const dayE = daysAgo(2);
  const dueAt = at(daysAgo(1), 0, 30);
  await paths.user(sched).set({ utcOffsetMinutes: OFFSET, analysisOffsetMinutes: OFFSET, analysisNextDueAt: dueAt });
  await journal(sched, "e1", dayE, 18, 0, { title: "Quiet day", content: "Read in the park for an hour. It was nice to not think about anything for a while.", mood: "calm" });
  const outcomes = await processUser(await paths.user(sched).get(), new Date(), apiKey);
  const user = await paths.user(sched).get();
  const next = user.get("analysisNextDueAt").toDate();
  const tomorrow = localDateKey(new Date(Date.now() + DAY), OFFSET);
  check("scheduler: analyses the day before the due time",
    outcomes[0]?.dateKey === dayE && outcomes[0]?.status === "completed", JSON.stringify(outcomes));
  check("scheduler: catches up the missed empty day", outcomes[1]?.dateKey === daysAgo(1) && outcomes[1]?.status === "no_activity");
  check("scheduler: next run is 00:30 local tomorrow",
    localDateKey(next, OFFSET) === tomorrow && next.getTime() === at(tomorrow, 0, 30).toMillis(), next.toISOString());

  console.log(`\n${passed} passed, ${failed} failed`);
  process.exit(failed ? 1 : 0);
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
