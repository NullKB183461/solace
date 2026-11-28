import { HttpsError, type CallableRequest } from "firebase-functions/v2/https";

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
