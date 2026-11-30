/**
 * Local-day helpers. Users store their UTC offset (minutes east of UTC) from
 * the device, so a "day" is the user's local calendar day.
 */

const MINUTE = 60 * 1000;
const DAY = 24 * 60 * MINUTE;

export function clampOffset(offset: unknown): number {
  const n = typeof offset === "number" && Number.isFinite(offset) ? offset : 0;
  return Math.max(-14 * 60, Math.min(14 * 60, Math.round(n)));
}

/** YYYY-MM-DD of the local calendar day containing [instant]. */
export function localDateKey(instant: Date, offsetMinutes: number): string {
  const local = new Date(instant.getTime() + offsetMinutes * MINUTE);
  return local.toISOString().slice(0, 10);
}

/** UTC instants bounding the local day [dateKey] (start inclusive, end exclusive). */
export function localDayRange(
  dateKey: string,
  offsetMinutes: number,
): { start: Date; end: Date } {
  const [y, m, d] = dateKey.split("-").map(Number);
  const startUtc = Date.UTC(y, m - 1, d) - offsetMinutes * MINUTE;
  return { start: new Date(startUtc), end: new Date(startUtc + DAY) };
}

/** Previous local day relative to [now]. */
export function previousLocalDateKey(now: Date, offsetMinutes: number): string {
  return localDateKey(new Date(now.getTime() - DAY), offsetMinutes);
}

/**
 * Next UTC instant at which local time is [hour]:[minute], strictly after
 * [now]. Used to schedule each user's daily analysis.
 */
export function nextLocalTime(
  now: Date,
  offsetMinutes: number,
  hour: number,
  minute: number,
): Date {
  const todayKey = localDateKey(now, offsetMinutes);
  const { start } = localDayRange(todayKey, offsetMinutes);
  let candidate = new Date(start.getTime() + (hour * 60 + minute) * MINUTE);
  if (candidate.getTime() <= now.getTime()) {
    candidate = new Date(candidate.getTime() + DAY);
  }
  return candidate;
}

export function daysBetween(a: Date, b: Date): number {
  return Math.abs(a.getTime() - b.getTime()) / DAY;
}
