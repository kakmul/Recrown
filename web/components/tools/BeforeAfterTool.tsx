"use client";

import { useCallback, useEffect, useRef, useState } from "react";
import { isDay, showDay } from "@/lib/dates";
import { cannotOpen, openPhoto, save } from "@/lib/photo";
import { Choice, DateField, PhotoButton } from "./fields";
import s from "./tools.module.css";

const WIDTH = 900;
const HEIGHT = 1200;

type Shot = {
  picture: HTMLCanvasElement | null;
  example: boolean;
  date: string;
  /** How far the photo is enlarged past filling the frame, and where it sits in it. */
  zoom: number;
  x: number;
  y: number;
};

const blank: Shot = { picture: null, example: true, date: "", zoom: 1, x: 0, y: 0 };
const sides = ["before", "after"] as const;
type Side = (typeof sides)[number];
const names = { before: "Before", after: "After" };

const views = [
  { id: "slide", label: "Slide" },
  { id: "beside", label: "Side by side" },
  { id: "over", label: "See-through" },
] as const;

/** Fills the frame with the photo, then moves it as far as its edges allow. */
function draw(ctx: CanvasRenderingContext2D, shot: Shot, left: number, top: number, width: number, height: number) {
  ctx.save();
  ctx.beginPath();
  ctx.rect(left, top, width, height);
  ctx.clip();
  ctx.fillStyle = "#cfcdc4";
  ctx.fillRect(left, top, width, height);
  if (shot.picture) {
    const { width: w, height: h } = shot.picture;
    const scale = Math.max(width / w, height / h) * shot.zoom;
    const spareX = (w * scale - width) / 2;
    const spareY = (h * scale - height) / 2;
    ctx.imageSmoothingQuality = "high";
    ctx.drawImage(shot.picture, left - spareX + shot.x * spareX, top - spareY + shot.y * spareY, w * scale, h * scale);
  }
  ctx.restore();
}

const tag = (side: Side, shot: Shot) => (isDay(shot.date) ? showDay(shot.date) : names[side]);

export function BeforeAfterTool() {
  const [shots, setShots] = useState<Record<Side, Shot>>({ before: blank, after: blank });
  const [view, setView] = useState<(typeof views)[number]["id"]>("slide");
  const [at, setAt] = useState(50);
  const [problem, setProblem] = useState("");
  const canvases = useRef<Record<Side, HTMLCanvasElement | null>>({ before: null, after: null });

  const change = useCallback((side: Side, part: Partial<Shot>) => {
    setShots((all) => ({ ...all, [side]: { ...all[side], ...part } }));
  }, []);

  // The example keeps the tool from starting out empty. A photo picked meanwhile wins.
  useEffect(() => {
    let left = false;
    for (const side of sides) {
      openPhoto(`/scan/${side === "before" ? "baseline" : "latest"}/front.webp`)
        .then(({ picture }) => {
          if (!left) setShots((all) => (all[side].picture ? all : { ...all, [side]: { ...all[side], picture } }));
        })
        .catch(() => {});
    }
    return () => {
      left = true;
    };
  }, []);

  useEffect(() => {
    for (const side of sides) {
      const ctx = canvases.current[side]?.getContext("2d");
      if (ctx) draw(ctx, shots[side], 0, 0, WIDTH, HEIGHT);
    }
  }, [shots]);

  const pick = async (side: Side, file: File) => {
    try {
      const { picture } = await openPhoto(file);
      setProblem("");
      change(side, { picture, example: false, zoom: 1, x: 0, y: 0 });
    } catch {
      setProblem(cannotOpen);
    }
  };

  const mine = !shots.before.example && !shots.after.example;

  const download = () => {
    const bar = 96;
    const sheet = document.createElement("canvas");
    sheet.width = WIDTH * 2 + 12;
    sheet.height = HEIGHT + bar;
    const ctx = sheet.getContext("2d")!;
    ctx.fillStyle = "#0b1d18";
    ctx.fillRect(0, 0, sheet.width, sheet.height);
    ctx.font = "600 40px -apple-system, system-ui, sans-serif";
    ctx.textAlign = "center";
    ctx.textBaseline = "middle";
    sides.forEach((side, i) => {
      const left = i * (WIDTH + 12);
      draw(ctx, shots[side], left, 0, WIDTH, HEIGHT);
      ctx.fillStyle = "#f4efe4";
      ctx.fillText(tag(side, shots[side]), left + WIDTH / 2, HEIGHT + bar / 2);
    });
    sheet.toBlob((blob) => blob && save(blob, "hair-before-and-after.jpg"), "image/jpeg", 0.92);
  };

  return (
    <div className={`${s.panel} ${s.compare}`}>
      <div className={s.stand}>
        <div className={s.frame} data-view={view} style={{ "--at": `${at}%` } as React.CSSProperties}>
          {(["after", "before"] as const).map((side) => (
            <div key={side} data-side={side}>
              <canvas
                ref={(node) => {
                  canvases.current[side] = node;
                }}
                width={WIDTH}
                height={HEIGHT}
                role="img"
                aria-label={shots[side].example ? `Example ${side} photo` : `Your ${side} photo`}
              />
              <span>{tag(side, shots[side])}</span>
            </div>
          ))}
          {view === "slide" && (
            <>
              <input
                type="range"
                min={0}
                max={100}
                step={0.5}
                value={at}
                onChange={(e) => setAt(Number(e.target.value))}
                aria-label="Divider between before and after"
                aria-valuetext={`${Math.round(at)}% before`}
              />
              <i aria-hidden="true">
                <svg width="22" height="22" viewBox="0 0 22 22" fill="none" stroke="currentColor" strokeWidth="2.2" strokeLinecap="round" strokeLinejoin="round">
                  <path d="M8 5.5 2.8 11 8 16.5M14 5.5 19.2 11 14 16.5" />
                </svg>
              </i>
            </>
          )}
        </div>
        {(shots.before.example || shots.after.example) && (
          <p className="note">{mine ? "" : "Example images until you add your own two photos."}</p>
        )}
      </div>

      <div className={s.controls}>
        <Choice label="View" options={views} value={view} onChange={setView} />
        <div className={s.shots}>
          {sides.map((side) => {
            const shot = shots[side];
            const slider = (label: string, key: "zoom" | "x" | "y", min: number, max: number) => (
              <label>
                <span>{label}</span>
                <input type="range" min={min} max={max} step={0.01} value={shot[key]} onChange={(e) => change(side, { [key]: Number(e.target.value) })} aria-label={`${names[side]}: ${label.toLowerCase()}`} />
              </label>
            );
            return (
              <fieldset key={side} className={s.shot}>
                <legend>{names[side]}</legend>
                <PhotoButton label={shot.example ? `Add your ${side} photo` : "Change photo"} quiet={!shot.example} onPick={(file) => pick(side, file)} />
                {!shot.example && (
                  <>
                    <DateField label="Date" value={shot.date} onChange={(date) => change(side, { date })} />
                    <div className={s.sliders}>
                      {slider("Size", "zoom", 1, 3)}
                      {slider("Left and right", "x", -1, 1)}
                      {slider("Up and down", "y", -1, 1)}
                    </div>
                  </>
                )}
              </fieldset>
            );
          })}
        </div>
        {problem && (
          <p className={s.problem} role="alert">
            {problem}
          </p>
        )}
        <button type="button" className={s.button} onClick={download} disabled={!mine}>
          Save side by side
        </button>
        <p className="note">Your photos stay in this browser. Nothing is uploaded, and closing the page clears them.</p>
      </div>
    </div>
  );
}
