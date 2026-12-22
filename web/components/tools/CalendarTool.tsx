"use client";

import { useState } from "react";
import { addDays, addMonths, calendarFile, isDay, showDay, showWeekday, type Day } from "@/lib/dates";
import { save } from "@/lib/photo";
import { Choice, DateField, useToday } from "./fields";
import s from "./tools.module.css";

const paces = [
  { id: "biweekly", label: "Every 2 weeks", count: 26, next: (day: Day, i: number) => addDays(day, i * 14) },
  { id: "monthly", label: "Every month", count: 12, next: (day: Day, i: number) => addMonths(day, i) },
  { id: "quarterly", label: "Every 3 months", count: 4, next: (day: Day, i: number) => addMonths(day, i * 3) },
] as const;

export function CalendarTool() {
  const now = useToday();
  const [picked, setPicked] = useState<string | null>(null);
  const [id, setId] = useState<(typeof paces)[number]["id"]>("monthly");
  const start = picked ?? now;
  const pace = paces.find((option) => option.id === id)!;
  const days = isDay(start) ? Array.from({ length: pace.count + 1 }, (_, i) => pace.next(start, i)) : [];

  const download = () => {
    const events = days.map((day, i) => ({
      day,
      title: i === 0 ? "Hair photos: your baseline" : `Hair photos: set ${i + 1}`,
      note: "Front, left, right, top and back. Same spot, same light, dry hair.",
    }));
    save(new Blob([calendarFile(events, new Date())], { type: "text/calendar" }), "hair-calendar.ics");
  };

  return (
    <div className={s.panel}>
      <div className={s.controls}>
        <DateField label="First photo day" value={start} onChange={setPicked} />
        <Choice label="Then" options={paces} value={id} onChange={setId} />
        <button type="button" className={s.button} onClick={download} disabled={!days.length}>
          Add to my calendar
        </button>
        <p className="note">You get a small .ics file. Open it, and your phone or computer asks which calendar to add the days to.</p>
      </div>
      <div className={s.result} aria-live="polite">
        {days.length ? (
          <>
            <p className={s.headline}>{days.length} photo days in one year</p>
            <ol className={s.days}>
              {days.map((day, i) => (
                <li key={day} data-first={i === 0 || undefined}>
                  <strong>{showDay(day)}</strong>
                  <span>{i === 0 ? "Baseline" : showWeekday(day)}</span>
                </li>
              ))}
            </ol>
          </>
        ) : (
          <p className={s.empty}>Pick a first photo day to see your year.</p>
        )}
      </div>
    </div>
  );
}
