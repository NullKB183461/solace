/**
 * Work that should finish after a response is sent.
 *
 * Cloud Functions: no runner is installed. Post-reply work runs from the
 * `onAlexReplyCreated` trigger, so `runAfterReply` does nothing, and
 * `runInBackground` simply awaits the work before the callable returns.
 *
 * Standalone server (Vercel / local Express): no triggers, so it installs
 * runners that keep the work alive after the response (Vercel: waitUntil).
 */
export type AfterReplyRunner = (uid: string, cid: string, replyIndex: number) => void;
export type BackgroundRunner = (work: Promise<unknown>) => void;

let afterReply: AfterReplyRunner | null = null;
let background: BackgroundRunner | null = null;

export function setAfterReplyRunner(fn: AfterReplyRunner | null): void {
  afterReply = fn;
}

export function runAfterReply(uid: string, cid: string, replyIndex: number): void {
  afterReply?.(uid, cid, replyIndex);
}

export function setBackgroundRunner(fn: BackgroundRunner | null): void {
  background = fn;
}

/** Hands [work] to the host's background runner, or awaits it if there is none. */
export async function runInBackground(work: () => Promise<void>): Promise<void> {
  if (background) {
    background(work());
    return;
  }
  await work();
}
