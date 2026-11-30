import { initializeApp, getApps } from "firebase-admin/app";
import {
  getFirestore,
  Firestore,
  Timestamp,
  FieldValue,
} from "firebase-admin/firestore";

if (getApps().length === 0) initializeApp();

export const db: Firestore = getFirestore();
export { Timestamp, FieldValue };

/** All per-user data lives under users/{uid}; paths are built only here. */
export const paths = {
  user: (uid: string) => db.collection("users").doc(uid),
  journals: (uid: string) => paths.user(uid).collection("journals"),
  moods: (uid: string) => paths.user(uid).collection("moods"),
  conversations: (uid: string) => paths.user(uid).collection("conversations"),
  conversation: (uid: string, cid: string) =>
    paths.conversations(uid).doc(cid),
  messages: (uid: string, cid: string) =>
    paths.conversation(uid, cid).collection("messages"),
  memories: (uid: string) => paths.user(uid).collection("memories"),
  dailyAnalyses: (uid: string) => paths.user(uid).collection("daily_analyses"),
  dailyQuote: (uid: string) =>
    paths.user(uid).collection("daily_quote").doc("current"),
  settings: (uid: string) =>
    paths.user(uid).collection("settings").doc("preferences"),
};

export function toDate(value: unknown): Date | null {
  if (value instanceof Timestamp) return value.toDate();
  if (value instanceof Date) return value;
  return null;
}
