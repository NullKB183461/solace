/**
 * Seeds the local emulators with a test account for checking the Mood
 * calendar: journals on 10 days, moods on several days, a few daily
 * analyses. Emulator only (refuses to run without FIRESTORE_EMULATOR_HOST).
 *
 *   node functions/scripts/seed-mood-calendar.mjs
 */
import { createRequire } from "module";

const require = createRequire(import.meta.url);
process.env.FIRESTORE_EMULATOR_HOST ??= "127.0.0.1:8080";
if (!/^(127\.0\.0\.1|localhost)/.test(process.env.FIRESTORE_EMULATOR_HOST)) {
  throw new Error("Refusing to seed a non-emulator Firestore.");
}
const PROJECT = "solace-164ca";
const { initializeApp } = require("firebase-admin/app");
const { getFirestore, Timestamp } = require("firebase-admin/firestore");
initializeApp({ projectId: PROJECT });
const db = getFirestore();

const EMAIL = "calendar.test@example.com";
const PASSWORD = "solaceTest123";

async function account() {
  const base = "http://127.0.0.1:9099/identitytoolkit.googleapis.com/v1";
  const body = JSON.stringify({ email: EMAIL, password: PASSWORD, returnSecureToken: true });
  let res = await fetch(`${base}/accounts:signUp?key=fake`, { method: "POST", headers: { "Content-Type": "application/json" }, body });
  let j = await res.json();
  if (!j.localId) {
    res = await fetch(`${base}/accounts:signInWithPassword?key=fake`, { method: "POST", headers: { "Content-Type": "application/json" }, body });
    j = await res.json();
  }
  await fetch(`${base}/accounts:update?key=fake`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ idToken: j.idToken, displayName: "Mia" }),
  });
  return j.localId;
}

const DAY = 86400000;
const todayUtc = Date.UTC(new Date().getUTCFullYear(), new Date().getUTCMonth(), new Date().getUTCDate());
const at = (daysAgo, hour) => new Date(todayUtc - daysAgo * DAY + hour * 3600000);
const key = (daysAgo) => new Date(todayUtc - daysAgo * DAY).toISOString().slice(0, 10);

const journals = [
  [1, 21, "Quiet evening", "Finally finished the chapter I was stuck on. Felt lighter afterwards and made tea.", "calm", "Reflection"],
  [2, 9, "Morning nerves", "Woke up anxious about the presentation. Practised twice on the bus.", "stressed", "Work"],
  [2, 22, "It went okay", "The presentation went better than I feared. My manager asked good questions.", null, "Work"],
  [4, 20, "Call with Mum", "Long call with Mum. We laughed about old holidays. Miss home a bit.", null, "Relationships"],
  [5, 19, "Park walk", "Walked around the lake in the sun. Grateful for small things today.", "joyful", "Gratitude"],
  [7, 23, "Restless", "Couldn't sleep. Too much on my mind about the move next month.", "low", "Health"],
  [9, 18, "Ordinary Tuesday", "Nothing special happened. Cooked pasta, watched a film.", "okay", "Reflection"],
  [12, 21, "New plant", "Bought a monstera for the window. The flat feels more like mine.", "calm", "Reflection"],
  [15, 20, "Old entry A", "An older entry that should not appear in the 7-day history.", null, "Reflection"],
  [20, 20, "Old entry B", "Another older entry, outside the newest 7 journaled days.", null, "Reflection"],
  [35, 20, "Last month", "An entry from last month, for checking month navigation.", "calm", "Reflection"],
];
const moods = [
  [0, 8, "calm", ["Peaceful", "Focused"], "Slow, good morning."],
  [1, 20, "low", ["Tired"], ""],
  [2, 8, "stressed", ["Anxious", "Overwhelmed"], "Presentation day."],
  [3, 18, "calm", ["Relaxed"], "Mood only, no journal."],
  [5, 18, "joyful", ["Grateful", "Hopeful"], ""],
  [9, 17, "okay", [], ""],
];
const analyses = [
  [1, "completed", "You moved from feeling stuck to a sense of relief after finishing the chapter, and you closed the day with a calming ritual. Tiredness showed up in your check-in, which may reflect the effort of the last few days.", ["progress on writing", "rest and recovery"]],
  [2, "completed", "The day started with anticipatory anxiety about the presentation, which you met with preparation. By evening you described it as going better than feared, suggesting your worries may have overestimated the risk.", ["work presentation", "anticipatory anxiety", "relief"]],
  [5, "completed", "A bright, grateful day. Time outdoors in the sun appears linked to your joyful mood and hopeful feelings.", ["gratitude", "nature"]],
  [7, "failed", null, []],
];

async function main() {
  const uid = await account();
  const user = db.collection("users").doc(uid);
  await db.recursiveDelete(user);
  await user.set({
    name: "Mia", email: EMAIL, bio: "", joinedAt: Timestamp.fromDate(at(40, 9)),
    updatedAt: Timestamp.now(), utcOffsetMinutes: 0,
  });
  await user.collection("settings").doc("preferences").set({ onboardingDone: true, themeMode: "dark", updatedAt: Timestamp.now() });
  let n = 0;
  for (const [ago, h, title, content, mood, category] of journals) {
    const t = Timestamp.fromDate(at(ago, h));
    await user.collection("journals").doc(`seedj${n++}`).set({ title, content, mood, category, tags: [], createdAt: t, updatedAt: t });
  }
  n = 0;
  for (const [ago, h, mood, emotions, note] of moods) {
    const t = Timestamp.fromDate(at(ago, h));
    await user.collection("moods").doc(`seedm${n++}`).set({ mood, emotions, note, date: t, createdAt: t, updatedAt: t });
  }
  for (const [ago, status, overview, themes] of analyses) {
    await user.collection("daily_analyses").doc(key(ago)).set({
      date: key(ago), status, attempts: 1, utcOffsetMinutes: 0,
      analysis: overview ? { overview, themes: themes.map((t) => ({ theme: t, description: "", sources: ["journal"] })) } : null,
      updatedAt: Timestamp.now(),
    });
  }
  console.log(`seeded uid=${uid} today=${key(0)} (${EMAIL})`);
}
main().then(() => process.exit(0), (e) => { console.error(e); process.exit(1); });
