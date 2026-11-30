/**
 * Post-reply work (memory extraction, rolling summary, title).
 *
 * In Cloud Functions this runs from the `onAlexReplyCreated` Firestore
 * trigger, so no runner is installed and `runAfterReply` does nothing.
 * The standalone server (Vercel / local Express) has no triggers, so it
 * installs a runner that does the work after the reply is saved.
 */
export type AfterReplyRunner = (uid: string, cid: string, replyIndex: number) => void;

let runner: AfterReplyRunner | null = null;

export function setAfterReplyRunner(fn: AfterReplyRunner | null): void {
  runner = fn;
}

export function runAfterReply(uid: string, cid: string, replyIndex: number): void {
  runner?.(uid, cid, replyIndex);
}
