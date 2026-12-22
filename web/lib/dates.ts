/** Calendar days as "2026-12-22", kept free of clocks and time zones. */
export type Day = string;

const pad = (n: number, width = 2) => String(n).padStart(width, "0");

function parts(day: Day): [number, number, number] {
  const [y, m, d] = day.split("-").map(Number);
  return [y, m, d];
}

const fromUTC = (date: Date): Day => `${pad(date.getUTCFullYear(), 4)}-${pad(date.getUTCMonth() + 1)}-${pad(date.getUTCDate())}`;

const toUTC = (day: Day) => {
  const [y, m, d] = parts(day);
  return new Date(Date.UTC(y, m - 1, d));
};

export function isDay(value: string): boolean {
  if (!/^\d{4}-\d{2}-\d{2}$/.test(value)) return false;
  const [y] = parts(value);
  return y >= 1950 && y <= 2150 && fromUTC(toUTC(value)) === value;
}

export function addDays(day: Day, days: number): Day {
  const date = toUTC(day);
  date.setUTCDate(date.getUTCDate() + days);
  return fromUTC(date);
}

/** A month after January 31 is the last day of February. */
export function addMonths(day: Day, months: number): Day {
  const [y, m, d] = parts(day);
  const last = new Date(Date.UTC(y, m - 1 + months + 1, 0)).getUTCDate();
  return fromUTC(new Date(Date.UTC(y, m - 1 + months, Math.min(d, last))));
}

export function daysBetween(from: Day, to: Day): number {
  return Math.round((toUTC(to).getTime() - toUTC(from).getTime()) / 86_400_000);
}

const long = new Intl.DateTimeFormat("en-US", { month: "short", day: "numeric", year: "numeric", timeZone: "UTC" });
const weekday = new Intl.DateTimeFormat("en-US", { weekday: "long", timeZone: "UTC" });
const month = new Intl.DateTimeFormat("en-US", { month: "long", year: "numeric", timeZone: "UTC" });

export const showDay = (day: Day) => long.format(toUTC(day));
export const showWeekday = (day: Day) => weekday.format(toUTC(day));
export const showMonth = (day: Day) => month.format(toUTC(day));

/** Today where the visitor is. Only call this in the browser. */
export function today(): Day {
  const now = new Date();
  return `${now.getFullYear()}-${pad(now.getMonth() + 1)}-${pad(now.getDate())}`;
}

/** An iCalendar file with one all-day event per day given. */
export function calendarFile(events: { day: Day; title: string; note: string }[], stamp: Date): string {
  const text = (value: string) => value.replace(/[\\;,]/g, "\\$&").replace(/\n/g, "\\n");
  // Lines of an iCalendar file may be 75 bytes long; the rest goes on lines that start with a space.
  const fold = (line: string) => line.replace(/(.{70})(?=.)/gu, "$1\r\n ");
  const at = stamp.toISOString().replace(/[-:]|\.\d+/g, "");
  return [
    "BEGIN:VCALENDAR",
    "VERSION:2.0",
    "PRODID:-//Recrown//Hair calendar//EN",
    "CALSCALE:GREGORIAN",
    ...events.flatMap((event, i) => [
      "BEGIN:VEVENT",
      `UID:${event.day}-${i}-${at}@recrown`,
      `DTSTAMP:${at}`,
      `DTSTART;VALUE=DATE:${event.day.replaceAll("-", "")}`,
      `DTEND;VALUE=DATE:${addDays(event.day, 1).replaceAll("-", "")}`,
      fold(`SUMMARY:${text(event.title)}`),
      fold(`DESCRIPTION:${text(event.note)}`),
      "TRANSP:TRANSPARENT",
      "END:VEVENT",
    ]),
    "END:VCALENDAR",
    "",
  ].join("\r\n");
}
