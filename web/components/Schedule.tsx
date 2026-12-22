"use client";

import { useState } from "react";
import s from "./Schedule.module.css";

const paces = [
  { id: "biweekly", label: "Every 2 weeks", days: 14, count: 26 },
  { id: "monthly", label: "Every month", days: 365 / 12, count: 12 },
  { id: "quarterly", label: "Every 3 months", days: 365 / 4, count: 4 },
];

/** A year as a ruler: a small mark per week, a gold one for every scan. */
export function Schedule() {
  const [id, setId] = useState("monthly");
  const pace = paces.find((option) => option.id === id)!;

  return (
    <section className={`band ${s.schedule}`} aria-labelledby="schedule-title">
      <div className={s.head}>
        <h2 id="schedule-title">Hair changes slowly. Your scans keep its pace.</h2>
        <p className="lede">
          One look in the mirror says little. Photos taken weeks apart say more. Pick a rhythm, turn on reminders and
          Recrown lets you know the day your next scan is due.
        </p>
      </div>

      <fieldset className={s.paces}>
        <legend className="sr">How often to scan</legend>
        {paces.map((option) => (
          <label key={option.id}>
            <input type="radio" name="pace" checked={id === option.id} onChange={() => setId(option.id)} />
            <span>{option.label}</span>
          </label>
        ))}
      </fieldset>

      <div className={s.year} role="img" aria-label={`Your baseline, then ${pace.count} scans over a year`}>
        {Array.from({ length: 53 }, (_, week) => (
          <i key={week} style={{ left: `${(week / 52) * 100}%` }} />
        ))}
        {Array.from({ length: pace.count + 1 }, (_, scan) => (
          <b
            key={`${id}-${scan}`}
            data-first={scan === 0 || undefined}
            style={{ left: `${Math.min(100, ((scan * pace.days) / 365) * 100)}%`, animationDelay: `${(scan / pace.count) * 420}ms` }}
          />
        ))}
      </div>
      <div className={s.ends}>
        <span>Baseline</span>
        <span className={s.count}>{pace.count} scans in your first year</span>
        <span>One year on</span>
      </div>
    </section>
  );
}
