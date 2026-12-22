import { Refusal } from "./caller";

const day = 24 * 60 * 60 * 1000;

/**
 * How often one copy of the app may do each thing in a day. A first scan takes six portraits. In
 * the build with 3D models a scan takes four, with four uploads and two model steps: a model is
 * generated and then converted.
 */
const most = { portrait: 24, upload: 24, model: 12 };

const used = new Map<string, number[]>();

/**
 * Counts a paid step against the copy of the app asking for it. The counts live in this server
 * process and are lost when it goes away, so this slows misuse down and doesn't rule it out: the
 * spending limits set at OpenAI and Tripo are what caps the bill.
 */
export function count(step: keyof typeof most, caller: string, now = Date.now()) {
  const key = `${step} ${caller}`;
  const recent = (used.get(key) ?? []).filter((time) => now - time < day);
  if (recent.length >= most[step]) {
    throw new Refusal(403, "That’s as many scans as Recrown can build in a day. Try again tomorrow.");
  }
  recent.push(now);
  used.set(key, recent);
  if (used.size > 10_000) {
    for (const [other, times] of used) {
      if (times.every((time) => now - time >= day)) used.delete(other);
    }
  }
}
