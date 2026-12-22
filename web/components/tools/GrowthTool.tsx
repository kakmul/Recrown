"use client";

import { useState } from "react";
import { addDays, isDay, showMonth } from "@/lib/dates";
import { Choice, Field, useToday } from "./fields";
import s from "./tools.module.css";

const CM = 2.54;
const units = [
  { id: "in", label: "Inches" },
  { id: "cm", label: "Centimeters" },
] as const;
type Unit = (typeof units)[number]["id"];

/** Inches a month. The outer two are the average range given by the source on the page. */
const speeds = [
  { label: "Fast", rate: 0.7 },
  { label: "In between", rate: 0.5 },
  { label: "Slow", rate: 0.2 },
];

const trims = [
  { id: "0", label: "No trims" },
  { id: "6", label: "Every 6 months" },
  { id: "3", label: "Every 3 months" },
] as const;

const convert = (text: string, to: Unit) => {
  const value = Number.parseFloat(text);
  if (!Number.isFinite(value)) return text;
  return String(Math.round((to === "cm" ? value * CM : value / CM) * 10) / 10);
};

function span(months: number) {
  if (months < 1) return "Under a month";
  if (months < 24) return `${Math.round(months)} ${Math.round(months) === 1 ? "month" : "months"}`;
  return `${(Math.round((months / 12) * 2) / 2).toString()} years`;
}

export function GrowthTool() {
  const now = useToday();
  const [unit, setUnit] = useState<Unit>("in");
  const [from, setFrom] = useState("2");
  const [to, setTo] = useState("6");
  const [every, setEvery] = useState<(typeof trims)[number]["id"]>("0");

  const inch = (text: string) => Number.parseFloat(text) / (unit === "cm" ? CM : 1);
  const gap = inch(to) - inch(from);
  const valid = inch(from) >= 0 && inch(to) <= 80 && gap > 0;
  // Each trim takes off half an inch.
  const lost = every === "0" ? 0 : 0.5 / Number(every);

  const field = (label: string, value: string, set: (value: string) => void) => (
    <Field label={label}>
      {(id) => (
        <span className={s.unit}>
          <input id={id} type="number" inputMode="decimal" min={0} max={unit === "cm" ? 200 : 80} step="any" value={value} onChange={(e) => set(e.target.value)} />
          <i aria-hidden="true">{unit}</i>
        </span>
      )}
    </Field>
  );

  return (
    <div className={s.panel}>
      <div className={s.controls}>
        <Choice
          label="Measure in"
          options={units}
          value={unit}
          onChange={(next) => {
            if (next === unit) return;
            setUnit(next);
            setFrom(convert(from, next));
            setTo(convert(to, next));
          }}
        />
        <div className={s.pair}>
          {field("Length now", from, setFrom)}
          {field("Length you want", to, setTo)}
        </div>
        <Choice label={`Trims of ${unit === "in" ? "half an inch" : "1.3 cm"}`} options={trims} value={every} onChange={setEvery} />
      </div>
      <div className={s.result} aria-live="polite">
        {valid ? (
          <>
            <p className={s.headline}>
              {(Math.round(gap * (unit === "cm" ? CM : 1) * 10) / 10).toString()} {unit} to grow
            </p>
            <ul className={s.speeds}>
              {speeds.map(({ label, rate }) => {
                const months = rate > lost ? gap / (rate - lost) : null;
                const day = months !== null && isDay(now) ? addDays(now, Math.round(months * 30.44)) : "";
                return (
                  <li key={label}>
                    <span>
                      {label}, {unit === "in" ? `${rate} in` : `${(rate * CM).toFixed(1)} cm`} a month
                    </span>
                    <strong>{months === null ? "Not with these trims" : span(months)}</strong>
                    {isDay(day) && <em>around {showMonth(day)}</em>}
                  </li>
                );
              })}
            </ul>
          </>
        ) : (
          <p className={s.empty}>Enter the length you have now and a longer one you want.</p>
        )}
      </div>
    </div>
  );
}
