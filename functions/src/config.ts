/**
 * Centralised configuration and secret access.
 *
 * Production: secrets come from Google Cloud Secret Manager via
 * `defineSecret` (set them with `firebase functions:secrets:set NAME`).
 * Emulator: secrets come from the project-root `.env` file, which is
 * git-ignored. Values are never logged or returned to clients.
 */
import * as fs from "fs";
import * as path from "path";
import { defineSecret } from "firebase-functions/params";

export const API_NINJAS_API_KEY = defineSecret("API_NINJAS_API_KEY");
export const GROQ_ANALYSIS_API_KEY = defineSecret("GROQ_ANALYSIS_API_KEY");
export const GROQ_ALEX_API_KEY = defineSecret("GROQ_ALEX_API_KEY");

type SecretParam = ReturnType<typeof defineSecret>;

export const isEmulator = process.env.FUNCTIONS_EMULATOR === "true";

/** Local .env is read in the Functions emulator or a server pointed at the emulators. */
const useLocalEnv = isEmulator || !!process.env.FIRESTORE_EMULATOR_HOST;

let localEnv: Record<string, string> | null = null;

/** Minimal `.env` parser (KEY=VALUE lines, `#` comments). */
export function parseEnv(text: string): Record<string, string> {
  const out: Record<string, string> = {};
  for (const raw of text.split(/\r?\n/)) {
    const line = raw.trim();
    if (!line || line.startsWith("#")) continue;
    const eq = line.indexOf("=");
    if (eq <= 0) continue;
    const key = line.slice(0, eq).trim();
    let value = line.slice(eq + 1).trim();
    if (
      (value.startsWith('"') && value.endsWith('"')) ||
      (value.startsWith("'") && value.endsWith("'"))
    ) {
      value = value.slice(1, -1);
    }
    out[key] = value;
  }
  return out;
}

function loadLocalEnv(): Record<string, string> {
  if (localEnv) return localEnv;
  // functions/lib/config.js -> project root is two levels up.
  const candidates = [
    path.resolve(__dirname, "../../.env"),
    path.resolve(process.cwd(), "../.env"),
    path.resolve(process.cwd(), ".env"),
  ];
  for (const file of candidates) {
    if (fs.existsSync(file)) {
      localEnv = parseEnv(fs.readFileSync(file, "utf8"));
      return localEnv;
    }
  }
  localEnv = {};
  return localEnv;
}

/** Reads a secret without ever exposing it outside the server. */
export function secretValue(secret: SecretParam): string {
  const name = secret.name;
  // Standalone server (Vercel etc.): plain environment variables.
  // Cloud Functions also exposes bound secrets as env vars.
  const value =
    process.env[name] ||
    (useLocalEnv ? loadLocalEnv()[name] ?? "" : "") ||
    (process.env.K_SERVICE ? secret.value() : "");
  if (!value) {
    throw new Error(`Missing server configuration: ${name}`);
  }
  return value;
}

function setting(name: string, fallback: string): string {
  const fromEnv = process.env[name];
  if (fromEnv) return fromEnv;
  if (useLocalEnv) {
    const local = loadLocalEnv()[name];
    if (local) return local;
  }
  return fallback;
}

export const models = {
  get alex(): string {
    return setting("GROQ_ALEX_MODEL", "openai/gpt-oss-120b");
  },
  get analysis(): string {
    return setting("GROQ_ANALYSIS_MODEL", "openai/gpt-oss-120b");
  },
};

/** Tunables for context management, retrieval and scheduling. */
export const limits = {
  maxUserMessageChars: 4000,
  /** Messages to Alex per user (see lib/rateLimit.ts). */
  alexMessagesPerMinute: 8,
  alexMessagesPerDay: 200,
  /** Deleting data needs a sign-in (or password check) this recent. */
  recentLoginMaxAgeSeconds: 600,
  recentMessageWindow: 20,
  recentMessageCharBudget: 12000,
  summaryTriggerCount: 28,
  summaryRefreshEvery: 12,
  extractionEveryMessages: 4,
  extractionLookbackMessages: 4,
  maxMemoriesInPrompt: 8,
  maxMemoriesScanned: 300,
  maxExtractionOps: 6,
  dailyContextLookbackDays: 7,
  maxDailyContextItems: 2,
  quoteTtlHours: 24,
  analysisLocalHour: 0,
  analysisLocalMinute: 30,
  analysisMaxAttempts: 3,
  analysisBatchSize: 50,
};

export const REGION = "us-central1";
