import { HttpsError, type CallableRequest } from "firebase-functions/v2/https";
import { limits } from "../config";

/**
 * The caller's identity always comes from the verified Firebase ID token,
 * never from request data, so a client cannot act as another user.
 */
export function requireUid(request: CallableRequest<unknown>): string {
  const uid = request.auth?.uid;
  if (!uid) {
    throw new HttpsError("unauthenticated", "Please sign in to continue.");
  }
  return uid;
}

/**
 * For irreversible actions (deleting data or the account): the caller must
 * have signed in or confirmed their password recently. Checked here, not
 * only in the app, so a stolen or long-lived session can't wipe an account.
 */
export function requireRecentLogin(
  request: CallableRequest<unknown>,
  nowSeconds = Math.floor(Date.now() / 1000),
  maxAgeSeconds = limits.recentLoginMaxAgeSeconds,
): void {
  const authTime = Number((request.auth?.token as { auth_time?: unknown } | undefined)?.auth_time);
  if (!Number.isFinite(authTime) || nowSeconds - authTime > maxAgeSeconds) {
    throw new HttpsError(
      "permission-denied",
      "For your security, please confirm your password and try again.",
      { reason: "recent-login-required" },
    );
  }
}

export function asRecord(data: unknown): Record<string, unknown> {
  if (!data || typeof data !== "object" || Array.isArray(data)) {
    throw new HttpsError("invalid-argument", "Invalid request.");
  }
  return data as Record<string, unknown>;
}

const ID_PATTERN = /^[A-Za-z0-9_-]{6,64}$/;

export function optionalId(value: unknown, field: string): string | null {
  if (value === undefined || value === null || value === "") return null;
  if (typeof value !== "string" || !ID_PATTERN.test(value)) {
    throw new HttpsError("invalid-argument", `Invalid ${field}.`);
  }
  return value;
}

export function requiredId(value: unknown, field: string): string {
  const id = optionalId(value, field);
  if (!id) throw new HttpsError("invalid-argument", `Missing ${field}.`);
  return id;
}
