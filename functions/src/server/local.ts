/**
 * Runs the standalone backend on this machine.
 *
 *   npm run server            (uses the real Firebase project; needs
 *                              FIREBASE_SERVICE_ACCOUNT or gcloud credentials)
 *   npm run server:emulators  (talks to the local Auth + Firestore emulators)
 *
 * Secrets come from environment variables, or the root .env when the
 * emulators are used.
 */
process.env.GCLOUD_PROJECT ??= "solace-164ca";
if (process.argv.includes("--emulators")) {
  process.env.FIRESTORE_EMULATOR_HOST ??= "127.0.0.1:8080";
  process.env.FIREBASE_AUTH_EMULATOR_HOST ??= "127.0.0.1:9099";
}

// eslint-disable-next-line @typescript-eslint/no-require-imports
const { createApp } = require("./app") as typeof import("./app");

const port = Number(process.env.PORT ?? 8787);
createApp().listen(port, () => {
  const target = process.env.FIRESTORE_EMULATOR_HOST ? "emulators" : "Firebase project";
  console.log(`Solace backend on http://localhost:${port}/api (${target})`);
});
