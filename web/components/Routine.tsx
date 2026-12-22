"use client";

import { useState } from "react";
import s from "./Routine.module.css";

/*
 * An example record of 26 weeks, a string per weekday from Sunday down and a letter per
 * week: "a" everything ticked off, "s" some of it, "n" none, "." not part of the record.
 * It starts on Monday, September 14, 2026; today, marked "t", is Tuesday, December 22.
 */
const RECORD = [
  ".aaaansaaaaaaaa",
  "aasnaaaaaaasaaa",
  "anaaaaasaaaaaat",
  "aaasaaaaaaaana",
  "aaaaaaaasanaaa",
  "aaaasaaanaaaaa",
  "nsssssnssnsssa",
];
const WEEKS = 26;
const MONTHS: [number, string][] = [
  [2, "Oct"],
  [7, "Nov"],
  [11, "Dec"],
  [15, "Jan"],
  [20, "Feb"],
  [24, "Mar"],
];
const FULL_BEFORE_TODAY = RECORD.join("").split("a").length - 1;
const STREAK_BEFORE_TODAY = 9;

const daily = [
  { id: "minoxidil", name: "Minoxidil", detail: "Topical or oral" },
  { id: "finasteride", name: "Finasteride", detail: "Or dutasteride" },
  { id: "supplements", name: "Supplements", detail: "Biotin, iron, vitamin D and similar" },
];

/** The app's scale for a day: red at nothing ticked off, orange at half, green at all of it. */
const HEAT: [number, number[]][] = [
  [0, [204, 84, 69]],
  [0.5, [222, 161, 64]],
  [0.8, [158, 194, 92]],
  [1, [61, 153, 92]],
];

function heat(share: number) {
  const i = Math.max(1, HEAT.findIndex(([at]) => at >= share));
  const [low, a] = HEAT[i - 1];
  const [high, b] = HEAT[i];
  const t = (share - low) / (high - low);
  return `rgb(${a.map((v, n) => Math.round(v + (b[n] - v) * t)).join(" ")})`;
}

const COLORS: Record<string, string> = { a: heat(1), s: heat(0.5), n: heat(0) };

export function Routine() {
  const [ticked, setTicked] = useState<string[]>(["minoxidil"]);
  const share = ticked.length / daily.length;
  const full = share === 1;
  const streak = STREAK_BEFORE_TODAY + (full ? 1 : 0);
  const fullDays = FULL_BEFORE_TODAY + (full ? 1 : 0);

  const toggle = (id: string) =>
    setTicked((now) => (now.includes(id) ? now.filter((other) => other !== id) : [...now, id]));

  return (
    <section className={`band ${s.routine}`} id="routine" aria-labelledby="routine-title">
      <div className={s.top}>
        <div className={s.words}>
          <h2 id="routine-title">Your hair routine, day by day.</h2>
          <p className="lede">
            Tick off what you use, from minoxidil and finasteride to medicated shampoo and microneedling. The calendar
            fills in behind you, full days and missed days alike. Finish today’s list and watch the marked square.
          </p>
        </div>
        <fieldset className={s.today}>
          <legend>
            Today <span>Tue, Dec 22</span>
          </legend>
          {daily.map((item) => (
            <label key={item.id}>
              <input type="checkbox" checked={ticked.includes(item.id)} onChange={() => toggle(item.id)} />
              <span className={s.name}>
                <b>{item.name}</b>
                {item.detail}
              </span>
              <svg className={s.tick} viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2.6" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
                <path d="m6.5 12.5 3.7 3.7 7.3-8" />
              </svg>
            </label>
          ))}
        </fieldset>
      </div>

      <figure className={s.record}>
        <div className={s.facts} aria-live="polite">
          <p>
            <b>{streak}</b> day streak
          </p>
          <p>
            <b>{fullDays}</b> full days since Sep 14
          </p>
        </div>
        <div
          className={s.map}
          role="img"
          aria-label={`Example calendar of 26 weeks: ${fullDays} full days since September 14, the rest partly done or missed. Today is ${full ? "complete" : ticked.length ? "partly done" : "not started"}.`}
        >
          {MONTHS.map(([week, name]) => (
            <span key={name} className={s.month} style={{ gridColumn: week + 1 }}>
              {name}
            </span>
          ))}
          {RECORD.map((row, day) =>
            Array.from({ length: WEEKS }, (_, week) => {
              const mark = row[week];
              const today = mark === "t";
              const color = today ? (ticked.length ? heat(share) : "#cfc8ba") : mark && COLORS[mark];
              return (
                <i
                  key={`${week}-${day}`}
                  data-today={today || undefined}
                  style={{ gridColumn: week + 1, gridRow: day + 2, background: color || undefined }}
                />
              );
            }),
          )}
        </div>
        <figcaption className="note">
          Example record. Recrown keeps track of what you tick off. It doesn’t tell you what to use: follow your doctor’s
          directions or the product label.
        </figcaption>
      </figure>
    </section>
  );
}
