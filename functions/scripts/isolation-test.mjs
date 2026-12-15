/**
 * Privacy and isolation checks against the local emulators: security rules
 * (two signed-in users and a signed-out caller) and the backend's ownership
 * checks, using the real standalone server in this process.
 *
 * Makes no AI calls and needs no API keys. From the project root:
 *
 *   cd functions && npm run build && cd ..
 *   firebase emulators:exec --only auth,firestore "node functions/scripts/isolation-test.mjs"
 *
 * Exits non-zero if any check fails. Prints no data and no secrets.
 */
import { createRequire } from "module";
import { fileURLToPath } from "url";
import path from "path";

const require = createRequire(import.meta.url);
const here = path.dirname(fileURLToPath(import.meta.url));
const PROJECT = "solace-164ca";
process.env.GCLOUD_PROJECT ??= PROJECT;
process.env.FIRESTORE_EMULATOR_HOST ??= "127.0.0.1:8080";
process.env.FIREBASE_AUTH_EMULATOR_HOST ??= "127.0.0.1:9099";
const AUTH = `http://${process.env.FIREBASE_AUTH_EMULATOR_HOST}`;
const FS = `http://${process.env.FIRESTORE_EMULATOR_HOST}/v1/projects/${PROJECT}/databases/(default)/documents`;

const lib = (p) => require(path.join(here, "..", "lib", p));
const { db, paths, Timestamp } = lib("lib/firestore.js");
const { createApp } = lib("server/app.js");
const { getAuth } = require("firebase-admin/auth");

let failed = 0;
function check(name, ok, detail = "") {
  if (!ok) failed++;
  console.log(`${ok ? "PASS" : "FAIL"}  ${name}${detail && !ok ? `  (${detail})` : ""}`);
}

// ------------------------------------------------------------------ helpers
async function signUp(email) {
  const res = await fetch(`${AUTH}/identitytoolkit.googleapis.com/v1/accounts:signUp?key=fake-api-key`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ email, password: "testpass123", returnSecureToken: true }),
  });
  const j = await res.json();
  if (!j.idToken) throw new Error("sign-up failed");
  return { uid: j.localId, token: j.idToken, email };
}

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

/** Client request through the security rules. Returns the HTTP status. */
async function client(user, method, docPath, data) {
  const res = await fetch(`${FS}/${docPath}`, {
    method,
    headers: {
      "Content-Type": "application/json",
      ...(user ? { Authorization: `Bearer ${user.token}` } : {}),
    },
    body: data ? JSON.stringify({ fields: Object.fromEntries(Object.entries(data).map(([k, v]) => [k, enc(v)])) }) : undefined,
  });
  await res.text();
  return res.status;
}
const read = (u, p) => client(u, "GET", p);
const write = (u, p, d) => client(u, "PATCH", p, d);
const remove = (u, p) => client(u, "DELETE", p);

let API;
async function call(userOrToken, name, data) {
  const token = typeof userOrToken === "string" ? userOrToken : userOrToken?.token;
  const res = await fetch(`${API}/${name}`, {
    method: "POST",
    headers: { "Content-Type": "application/json", ...(token ? { Authorization: `Bearer ${token}` } : {}) },
    body: JSON.stringify({ data }),
  });
  const j = await res.json().catch(() => ({}));
  return { status: res.status, result: j.result, status_name: j.error?.status, message: j.error?.message };
}

const exists = async (ref) => (await ref.get()).exists;

const profile = (u, name) => ({
  name,
  email: u.email,
  bio: "",
  joinedAt: new Date(),
  updatedAt: new Date(),
  utcOffsetMinutes: 480,
});
const journal = () => ({
  title: "Private",
  content: "private text",
  mood: "calm",
  category: "Reflection",
  tags: [],
  createdAt: new Date(),
  updatedAt: new Date(),
});
const mood = () => ({ mood: "low", emotions: ["Tired"], note: "private note", date: new Date(), createdAt: new Date(), updatedAt: new Date() });

const RENAME_MASK = "updateMask.fieldPaths=title&updateMask.fieldPaths=titleSource";

/** Server-owned data the backend would normally create. */
async function seedServerData(uid) {
  const now = Timestamp.now();
  await paths.conversation(uid, "conv000001").set({
    ownerId: uid, title: "Chat", titleSource: "auto", createdAt: now, updatedAt: now,
    lastMessagePreview: "private reply", messageCount: 2, summary: null, summaryMessageCount: 0, memoryCursor: 0, schemaVersion: 1,
  });
  // A conversation from before Alex had a single identity (legacy "mode").
  await paths.conversation(uid, "conv000002").set({
    ownerId: uid, title: "Old chat", titleSource: "auto", mode: "friend", createdAt: now, updatedAt: now,
    lastMessagePreview: "", messageCount: 0, summary: null, summaryMessageCount: 0, memoryCursor: 0, schemaVersion: 1,
  });
  await paths.messages(uid, "conv000001").doc("msg0000001").set({ role: "user", content: "private message", index: 0, createdAt: now });
  await paths.memories(uid).doc("mem0000001").set({
    content: "The user is training for a marathon.", category: "goal", context: "running", basis: "stated",
    keywords: ["marathon"], sourceConversationId: "conv000001", sourceMessageId: "msg0000001", importance: 7, confidence: 0.9,
    isActive: true, createdAt: now, updatedAt: now, lastReferencedAt: null, referenceCount: 0,
    archivedAt: null, archiveReason: null, history: [{ content: "older wording", changedAt: now }], schemaVersion: 1,
  });
  await paths.dailyAnalyses(uid).doc("2026-12-03").set({ status: "done", overview: "private overview" });
  await paths.dailyQuote(uid).set({ quote: "q", author: "a" });
}

// --------------------------------------------------------------------- run
async function main() {
  const server = createApp().listen(0);
  await new Promise((r) => server.once("listening", r));
  API = `http://127.0.0.1:${server.address().port}/api`;

  const stamp = Date.now();
  const A = await signUp(`iso-a-${stamp}@example.com`);
  const B = await signUp(`iso-b-${stamp}@example.com`);
  check("two separate test users", A.uid !== B.uid);

  // ------------------------------------------------------- rules: own data
  check("owner creates own profile", (await write(A, `users/${A.uid}`, profile(A, "Ann"))) === 200);
  check("owner writes own journal", (await write(A, `users/${A.uid}/journals/j1`, journal())) === 200);
  check("owner logs own mood", (await write(A, `users/${A.uid}/moods/m1`, mood())) === 200);
  check("owner saves own settings", (await write(A, `users/${A.uid}/settings/preferences`, { hidePreviews: true })) === 200);
  check("owner reads own journal", (await read(A, `users/${A.uid}/journals/j1`)) === 200);
  await write(B, `users/${B.uid}`, profile(B, "Bo"));
  await write(B, `users/${B.uid}/journals/jb`, journal());
  await seedServerData(A.uid);

  // ------------------------------------------------- rules: other user (B)
  for (const [what, p] of [
    ["profile", `users/${A.uid}`],
    ["journal", `users/${A.uid}/journals/j1`],
    ["mood", `users/${A.uid}/moods/m1`],
    ["settings", `users/${A.uid}/settings/preferences`],
    ["conversation", `users/${A.uid}/conversations/conv000001`],
    ["message", `users/${A.uid}/conversations/conv000001/messages/msg0000001`],
    ["memory", `users/${A.uid}/memories/mem0000001`],
    ["daily reflection", `users/${A.uid}/daily_analyses/2026-12-03`],
    ["daily quote", `users/${A.uid}/daily_quote/current`],
  ]) {
    check(`other user cannot read ${what}`, (await read(B, p)) === 403);
    check(`signed-out caller cannot read ${what}`, (await read(null, p)) === 403);
  }
  for (const col of ["journals", "moods", "conversations", "memories", "daily_analyses"]) {
    check(`other user cannot list ${col}`, (await read(B, `users/${A.uid}/${col}`)) === 403);
  }
  check("cannot list all users", (await read(B, "users")) === 403);
  check("other user cannot write into journals", (await write(B, `users/${A.uid}/journals/x1`, journal())) === 403);
  check("other user cannot overwrite a journal", (await write(B, `users/${A.uid}/journals/j1`, journal())) === 403);
  check("other user cannot delete a journal", (await remove(B, `users/${A.uid}/journals/j1`)) === 403);
  check("other user cannot delete a mood", (await remove(B, `users/${A.uid}/moods/m1`)) === 403);
  check("other user cannot change a profile", (await write(B, `users/${A.uid}`, profile(A, "Hacked"))) === 403);
  check("other user cannot rename a conversation",
    (await write(B, `users/${A.uid}/conversations/conv000001?${RENAME_MASK}`, { title: "x", titleSource: "user" })) === 403);
  check("journal still there after attempts", (await db.doc(`users/${A.uid}/journals/j1`).get()).get("content") === "private text");

  // --------------------------------------------- rules: server-owned data
  check("owner can rename a conversation", (await write(A, `users/${A.uid}/conversations/conv000001?${RENAME_MASK}`, { title: "Renamed", titleSource: "user" })) === 200);
  check("owner can rename an old conversation that has a mode", (await write(A, `users/${A.uid}/conversations/conv000002?${RENAME_MASK}`, { title: "Renamed old", titleSource: "user" })) === 200);
  check("clients can no longer set a conversation mode", (await write(A, `users/${A.uid}/conversations/conv000001?updateMask.fieldPaths=mode`, { mode: "friend" })) === 403);
  check("owner cannot create conversations", (await write(A, `users/${A.uid}/conversations/c2`, { title: "x" })) === 403);
  check("owner cannot write messages", (await write(A, `users/${A.uid}/conversations/conv000001/messages/m2`, { content: "x" })) === 403);
  check("owner cannot write memories", (await write(A, `users/${A.uid}/memories/m2`, { content: "x" })) === 403);
  check("owner cannot write reflections", (await write(A, `users/${A.uid}/daily_analyses/2026-12-04`, { overview: "x" })) === 403);
  check("owner cannot reset the message limit", (await write(A, `users/${A.uid}/limits/alex`, { dayCount: 0 })) === 403);
  check("owner cannot read the message limit", (await read(A, `users/${A.uid}/limits/alex`)) === 403);
  check("owner cannot set server scheduling fields",
    (await write(A, `users/${A.uid}`, { ...profile(A, "Ann"), analysisNextDueAt: new Date() })) === 403);
  check("unknown top-level collections are closed", (await write(A, "public/x", { a: 1 })) === 403);

  // ----------------------------------------------------- backend: callers
  check("backend: no token is rejected", (await call(null, "deleteMyMemory", { memoryId: "mem0000001" })).status === 401);
  check("backend: forged token is rejected", (await call("not-a-token", "deleteMyMemory", { memoryId: "mem0000001" })).status === 401);
  check("backend: unknown function", (await call(A, "constructor", {})).status === 404);
  const tick = await fetch(`${API}/tick`);
  check("backend: scheduler needs its secret", tick.status === 401);

  // ------------------------------------------ backend: ownership (B → A)
  const memRef = paths.memories(A.uid).doc("mem0000001");
  await call(B, "deleteMyMemory", { memoryId: "mem0000001" });
  check("other user cannot delete a memory", await exists(memRef));
  const upd = await call(B, "updateMyMemory", { memoryId: "mem0000001", content: "Rewritten by someone else." });
  check("other user cannot edit a memory", upd.status_name === "NOT_FOUND" && (await memRef.get()).get("content").includes("marathon"));
  await call(B, "deleteConversation", { conversationId: "conv000001" });
  check("other user cannot delete a conversation", await exists(paths.conversation(A.uid, "conv000001")));
  await call(B, "deleteMyData", { scope: "content", uid: A.uid });
  check("delete-my-data (with a spoofed uid) only touches the caller",
    (await exists(db.doc(`users/${A.uid}/journals/j1`))) && !(await exists(db.doc(`users/${B.uid}/journals/jb`))));

  // ----------------------------------------- backend: sensitive actions
  // The emulator can't mint an old sign-in, so shorten the allowed age
  // for a moment and let A's real sign-in grow older than it.
  const { limits } = lib("config.js");
  limits.recentLoginMaxAgeSeconds = 3;
  await new Promise((r) => setTimeout(r, 4500));
  const staleCall = await call(A, "deleteMyData", { scope: "content" });
  check("deleting data needs a recent sign-in", staleCall.status_name === "PERMISSION_DENIED", JSON.stringify(staleCall));
  check("nothing deleted after the refused request", await exists(db.doc(`users/${A.uid}/journals/j1`)));
  const staleAccount = await call(A, "deleteMyData", { scope: "account" });
  check("deleting the account needs a recent sign-in", staleAccount.status_name === "PERMISSION_DENIED");
  check("account still there after the refused request", await exists(paths.user(A.uid)));
  limits.recentLoginMaxAgeSeconds = 600;

  // ------------------------------------------------- backend: memories
  const fix = await call(A, "updateMyMemory", { memoryId: "mem0000001", content: "The user is training for a half marathon." });
  const fixed = (await memRef.get()).data();
  check("owner corrects a memory", fix.status === 200 && fixed.content.includes("half marathon"));
  check("correction is marked as stated by the user", fixed.basis === "stated");
  check("corrected wording is not kept", Array.isArray(fixed.history) && fixed.history.length === 0);
  await call(A, "deleteMyMemory", { memoryId: "mem0000001" });
  check("owner deletes a memory", !(await exists(memRef)));

  // ------------------------------------------------ backend: rate limit
  const today = new Date().toISOString().slice(0, 10);
  await paths.user(A.uid).collection("limits").doc("alex").set({ minuteStart: 0, minuteCount: 0, day: today, dayCount: 10_000 });
  // Older app versions still send a mode; it is ignored.
  const limited = await call(A, "sendAlexMessage", { text: "hello there", mode: "friend", clientMessageId: "client00001" });
  check("message limit stops sending before any AI call", limited.status_name === "RESOURCE_EXHAUSTED", JSON.stringify(limited));
  check("a limited message is not stored", (await paths.conversations(A.uid).get()).size === 2); // the two seeded ones

  // -------------------------------------------- backend: delete account
  const del = await call(A, "deleteMyData", { scope: "account" });
  check("owner deletes their account", del.status === 200 && del.result?.accountDeleted === true, JSON.stringify(del));
  const leftovers = await db.collection("users").doc(A.uid).listCollections();
  check("no profile or data left", !(await exists(paths.user(A.uid))) && leftovers.length === 0, leftovers.map((c) => c.id).join(","));
  let authGone = false;
  try {
    await getAuth().getUser(A.uid);
  } catch (e) {
    authGone = e?.code === "auth/user-not-found";
  }
  check("sign-in account removed", authGone);
  check("other user's account untouched", await exists(paths.user(B.uid)));

  server.close();
  console.log(failed === 0 ? "\nAll isolation checks passed." : `\n${failed} check(s) FAILED.`);
  process.exit(failed === 0 ? 0 : 1);
}

main().catch((e) => {
  console.error("isolation test crashed:", e?.message ?? e);
  process.exit(1);
});
