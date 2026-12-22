"use client";

import { useState } from "react";
import { Field } from "./fields";
import s from "./tools.module.css";

const week = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"];
const every = [true, true, true, true, true, true, true];
const on = (...days: number[]) => week.map((_, i) => days.includes(i));

type Item = { name: string; days: boolean[] };

const ideas: Item[] = [
  { name: "Minoxidil, morning", days: every },
  { name: "Minoxidil, evening", days: every },
  { name: "Finasteride", days: every },
  { name: "Medicated shampoo", days: on(0, 3) },
  { name: "Regular wash", days: on(5) },
  { name: "Conditioner", days: on(0, 3, 5) },
  { name: "Supplements", days: every },
  { name: "Scalp massage", days: on(0, 2, 4) },
  { name: "Progress photos", days: on(6) },
];

export function RoutineTool() {
  const [items, setItems] = useState<Item[]>([ideas[0], ideas[3], ideas[8]]);
  const [own, setOwn] = useState("");

  const has = (name: string) => items.some((item) => item.name.toLowerCase() === name.toLowerCase());
  const toggle = (idea: Item) => setItems(has(idea.name) ? items.filter((item) => item.name !== idea.name) : [...items, idea]);
  const flip = (name: string, day: number) =>
    setItems(items.map((item) => (item.name === name ? { ...item, days: item.days.map((set, i) => (i === day ? !set : set)) } : item)));

  return (
    <div className={`${s.panel} ${s.planner}`}>
      <div className={s.controls}>
        <fieldset className={s.choice}>
          <legend>What do you use?</legend>
          <div>
            {ideas.map((idea) => (
              <label key={idea.name}>
                <input type="checkbox" checked={has(idea.name)} onChange={() => toggle(idea)} />
                <span>{idea.name}</span>
              </label>
            ))}
          </div>
        </fieldset>
        <form
          className={s.add}
          onSubmit={(e) => {
            e.preventDefault();
            const name = own.trim();
            if (name && !has(name)) setItems([...items, { name, days: every }]);
            setOwn("");
          }}
        >
          <Field label="Something else">
            {(id) => <input id={id} type="text" value={own} maxLength={40} placeholder="Name it" onChange={(e) => setOwn(e.target.value)} />}
          </Field>
          <button type="submit" className={`${s.button} ${s.quiet}`} disabled={!own.trim()}>
            Add
          </button>
        </form>
        <button type="button" className={s.button} onClick={() => window.print()} disabled={!items.length}>
          Print the chart
        </button>
        <p className="note">
          The list is a set of ideas, not advice. Use each product the way its label or your doctor says. The chart is
          gone when you close the page, so print it or save it as a PDF.
        </p>
      </div>

      <div className={s.sheet}>
        {items.length ? (
          <table>
            <caption>My hair routine</caption>
            <thead>
              <tr>
                <th scope="col">
                  <span className="sr">What</span>
                </th>
                {week.map((day) => (
                  <th key={day} scope="col">
                    {day}
                  </th>
                ))}
              </tr>
            </thead>
            <tbody>
              {items.map((item) => (
                <tr key={item.name}>
                  <th scope="row">
                    {item.name}
                    {!ideas.some((idea) => idea.name === item.name) && (
                      <button type="button" onClick={() => setItems(items.filter((other) => other !== item))} aria-label={`Remove ${item.name}`}>
                        Remove
                      </button>
                    )}
                  </th>
                  {week.map((day, i) => (
                    <td key={day}>
                      <button type="button" aria-pressed={item.days[i]} aria-label={`${item.name}, ${day}`} onClick={() => flip(item.name, i)} />
                    </td>
                  ))}
                </tr>
              ))}
            </tbody>
          </table>
        ) : (
          <p className={s.empty}>Pick what you use, and your week appears here.</p>
        )}
        <p className="note">Tap a box to switch a day on or off. On paper, tick the boxes as you go.</p>
      </div>
    </div>
  );
}
