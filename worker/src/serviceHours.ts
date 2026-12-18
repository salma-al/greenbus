/** Minutes since midnight in Cairo for the given instant (handles Egypt's summer time). */
export function cairoMinutes(date: Date): number {
  const parts = new Intl.DateTimeFormat("en-GB", {
    timeZone: "Africa/Cairo",
    hour: "2-digit",
    minute: "2-digit",
    hourCycle: "h23",
  }).formatToParts(date);
  const hour = Number(parts.find((p) => p.type === "hour")?.value);
  const minute = Number(parts.find((p) => p.type === "minute")?.value);
  return hour * 60 + minute;
}

function parseHHMM(value: string): number {
  const match = /^(\d{1,2}):(\d{2})$/.exec(value.trim());
  if (!match) throw new Error(`Bad time "${value}", expected HH:MM`);
  return Number(match[1]) * 60 + Number(match[2]);
}

/**
 * True when `date` falls inside the service window, in Cairo time.
 * A window that ends before it starts (e.g. 05:00-01:00) runs past midnight.
 */
export function inServiceHours(date: Date, start: string, end: string): boolean {
  const now = cairoMinutes(date);
  const s = parseHHMM(start);
  const e = parseHHMM(end);
  return s <= e ? now >= s && now < e : now >= s || now < e;
}
