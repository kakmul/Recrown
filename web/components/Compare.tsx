"use client";

import Image from "next/image";
import { useState } from "react";
import { angles } from "@/lib/site";
import s from "./Compare.module.css";

export function Compare() {
  const [view, setView] = useState<(typeof angles)[number]["id"]>("front");
  const [at, setAt] = useState(50);

  return (
    <section className={`band ${s.compare}`} id="compare" aria-labelledby="compare-title">
      <div className={s.frame} style={{ "--at": `${at}%` } as React.CSSProperties}>
        {(["latest", "baseline"] as const).map((scan) => (
          <div key={scan} className={s[scan]}>
            {angles.map((angle) => (
              <Image
                key={angle.id}
                src={`/scan/${scan}/${angle.id}.webp`}
                alt={
                  angle.id === view
                    ? `${angle.title} of the example head, ${scan === "baseline" ? "first scan" : "three months later, thinner on top"}`
                    : ""
                }
                fill
                sizes="(max-width: 900px) 92vw, 600px"
                data-shown={angle.id === view || undefined}
              />
            ))}
          </div>
        ))}
        <span className={`${s.tag} ${s.first}`}>Sep 14, 2026</span>
        <span className={`${s.tag} ${s.last}`}>Dec 14, 2026</span>
        <input
          type="range"
          min={0}
          max={100}
          step={0.5}
          value={at}
          onChange={(e) => setAt(Number(e.target.value))}
          aria-label="Divider between the first scan and the latest one"
          aria-valuetext={`${Math.round(at)}% first scan`}
        />
        <span className={s.divider} aria-hidden="true">
          <svg width="22" height="22" viewBox="0 0 22 22" fill="none" stroke="currentColor" strokeWidth="2.2" strokeLinecap="round" strokeLinejoin="round">
            <path d="M8 5.5 2.8 11 8 16.5M14 5.5 19.2 11 14 16.5" />
          </svg>
        </span>
      </div>

      <div className={s.words}>
        <h2 id="compare-title">Then and now, one slide apart.</h2>
        <p className="lede">
          Is your hair growing, thinning, or does it just look that way today? Put your hair growth photos next to each
          other: pick any two scans, choose a view and drag the divider. They’re shown the way you took them.
        </p>
        <fieldset className={s.views}>
          <legend className="sr">View to compare</legend>
          {angles.map((angle) => (
            <label key={angle.id}>
              <input type="radio" name="view" value={angle.id} checked={view === angle.id} onChange={() => setView(angle.id)} />
              <span>{angle.short}</span>
            </label>
          ))}
        </fieldset>
        <p className={`note ${s.fine}`}>
          Example images made from the app’s sample head. Light, angle and hair length change how a photo looks, so take
          each scan in the same spot.
        </p>
      </div>
    </section>
  );
}
