"use client";

import { useState } from "react";
import { addDays, addMonths, calendarFile, daysBetween, isDay, showDay, type Day } from "@/lib/dates";
import { save } from "@/lib/photo";
import { Choice, DateField, useToday } from "./fields";
import s from "./tools.module.css";

/** Days or months after the start. */
type After = { days: number } | { months: number };

export type Plan = {
  id: string;
  label: string;
  steps: { from: After; to?: After; title: string; text: string }[];
};

const move = (day: Day, after: After) => ("days" in after ? addDays(day, after.days) : addMonths(day, after.months));

function sinceStart(days: number) {
  if (days < 0) return `Starts in ${-days} ${days === -1 ? "day" : "days"}`;
  if (days === 0) return "Today is day one";
  if (days < 60) return `Day ${days + 1}`;
  return `About ${Math.floor(days / 30.44)} months in`;
}

export function TimelineTool({ plans, choose, dateLabel, file }: { plans: Plan[]; choose: string; dateLabel: string; file: string }) {
  const now = useToday();
  const [picked, setPicked] = useState<string | null>(null);
  const [id, setId] = useState(plans[0].id);
  const start = picked ?? now;
  const plan = plans.find((option) => option.id === id)!;
  const ready = isDay(start) && isDay(now);
  const steps = ready ? plan.steps.map((step) => ({ ...step, day: move(start, step.from), end: step.to && move(start, step.to) })) : [];
  const current = steps.findLastIndex((step) => step.day <= now);

  const download = () => {
    const events = steps.map((step) => ({ day: step.day, title: step.title, note: step.text }));
    save(new Blob([calendarFile(events, new Date())], { type: "text/calendar" }), file);
  };

  return (
    <div className={s.panel}>
      <div className={s.controls}>
        {plans.length > 1 && <Choice label={choose} options={plans} value={id} onChange={setId} />}
        <DateField label={dateLabel} value={start} onChange={setPicked} />
        <button type="button" className={s.button} onClick={download} disabled={!ready}>
          Add to my calendar
        </button>
        <p className="note">These are usual ranges from the sources below, not a prediction. Your doctor’s advice comes first.</p>
      </div>
      <div className={s.result} aria-live="polite">
        {ready ? (
          <>
            <p className={s.headline}>{sinceStart(daysBetween(start, now))}</p>
            <ol className={s.timeline}>
              {steps.map((step, i) => (
                <li key={step.title} data-state={i < current ? "past" : i === current ? "now" : undefined}>
                  <span className={s.when}>
                    {showDay(step.day)}
                    {step.end && ` to ${showDay(step.end)}`}
                    {i === current && <b>You’re here</b>}
                  </span>
                  <strong>{step.title}</strong>
                  <p>{step.text}</p>
                </li>
              ))}
            </ol>
          </>
        ) : (
          <p className={s.empty}>Pick a date to see your timeline.</p>
        )}
      </div>
    </div>
  );
}
