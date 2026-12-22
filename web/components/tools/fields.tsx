"use client";

import { useId, useSyncExternalStore, type ReactNode } from "react";
import { today } from "@/lib/dates";
import s from "./tools.module.css";

const never = () => () => {};

/** Today's date, or "" until the page runs in a browser. */
export function useToday() {
  return useSyncExternalStore(never, today, () => "");
}

export function Field({ label, hint, children }: { label: string; hint?: string; children: (id: string) => ReactNode }) {
  const id = useId();
  return (
    <div className={s.field}>
      <label htmlFor={id}>{label}</label>
      {children(id)}
      {hint && <p className="note">{hint}</p>}
    </div>
  );
}

export function DateField({ label, value, onChange, hint }: { label: string; value: string; onChange: (day: string) => void; hint?: string }) {
  return (
    <Field label={label} hint={hint}>
      {(id) => <input id={id} type="date" value={value} min="1990-01-01" max="2100-12-31" onChange={(e) => onChange(e.target.value)} />}
    </Field>
  );
}

/** One choice out of a few, as pills. */
export function Choice<T extends string>({
  label,
  options,
  value,
  onChange,
}: {
  label: string;
  options: readonly { id: T; label: string }[];
  value: T;
  onChange: (id: T) => void;
}) {
  const name = useId();
  return (
    <fieldset className={s.choice}>
      <legend>{label}</legend>
      <div>
        {options.map((option) => (
          <label key={option.id}>
            <input type="radio" name={name} checked={value === option.id} onChange={() => onChange(option.id)} />
            <span>{option.label}</span>
          </label>
        ))}
      </div>
    </fieldset>
  );
}

/** A button that opens the photo picker. */
export function PhotoButton({ label, onPick, quiet = false }: { label: string; onPick: (file: File) => void; quiet?: boolean }) {
  return (
    <label className={`${s.button} ${quiet ? s.quiet : ""}`}>
      <input
        type="file"
        accept="image/*"
        onChange={(e) => {
          const file = e.target.files?.[0];
          if (file) onPick(file);
          // Lets the same photo be picked again.
          e.target.value = "";
        }}
      />
      {label}
    </label>
  );
}
