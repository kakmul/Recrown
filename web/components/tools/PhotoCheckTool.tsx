"use client";

import { useState } from "react";
import { cannotOpen, openPhoto, readPhoto, type Reading } from "@/lib/photo";
import { PhotoButton } from "./fields";
import s from "./tools.module.css";

type Line = { title: string; ok: boolean; text: string };

/** Turns the reading into plain advice. The limits are deliberately forgiving: only clear problems are named. */
function judge(reading: Reading, width: number, height: number): Line[] {
  const { middle, edge, dark, blown, detail } = reading;
  // Dark hair in good light fills the middle with dark tones too, so the walls have to be dark as well.
  const light: Omit<Line, "title"> =
    (middle < 50 && edge < 95) || dark > 0.45
      ? { ok: false, text: "It’s dark. Face a window or turn on more light, or thin and thick hair will look the same." }
      : middle > 205 || blown > 0.12
        ? { ok: false, text: "It’s very bright, and detail is lost. Turn off the flash or step back from the light." }
        : edge > 200 && edge - middle > 140
          ? { ok: false, text: "The light may be behind you. Turn around, so that it falls on your hair." }
          : { ok: true, text: "Bright enough, with detail in both the light and the dark parts." };
  // Measured against the brightness, or every dark photo would look blurry.
  const focus: Omit<Line, "title"> =
    detail / Math.max(middle, 1) < 0.13
      ? { ok: false, text: "It may be blurry. Rest the phone against something, use the timer and tap your hair on the screen to focus." }
      : { ok: true, text: "Fine detail is visible, so the photo looks sharp." };
  const small = Math.min(width, height) < 900;
  return [
    { title: "Light", ...light },
    { title: "Focus", ...focus },
    {
      title: "Size",
      ok: !small,
      text: small
        ? `${width} × ${height} pixels is small. Use the original from your camera, not a copy sent through a chat.`
        : `${width} × ${height} pixels is large enough to zoom in on.`,
    },
  ];
}

export function PhotoCheckTool() {
  const [result, setResult] = useState<{ src: string; lines: Line[] } | null>(null);
  const [problem, setProblem] = useState("");

  const pick = async (file: File) => {
    try {
      const { picture, width, height } = await openPhoto(file, 640);
      const data = picture.getContext("2d")!.getImageData(0, 0, picture.width, picture.height).data;
      setResult({ src: picture.toDataURL("image/jpeg", 0.85), lines: judge(readPhoto(data, picture.width, picture.height), width, height) });
      setProblem("");
    } catch {
      setResult(null);
      setProblem(cannotOpen);
    }
  };

  const bad = result?.lines.filter((line) => !line.ok).length ?? 0;

  return (
    <div className={s.panel}>
      <div className={s.controls}>
        {result && (
          // A picture made in this browser a moment ago, so there is nothing for next/image to fetch or resize.
          // eslint-disable-next-line @next/next/no-img-element
          <img className={s.checked} src={result.src} alt="The photo you chose" />
        )}
        <PhotoButton label={result ? "Check another photo" : "Choose a photo"} onPick={pick} />
        {problem && (
          <p className={s.problem} role="alert">
            {problem}
          </p>
        )}
        <p className="note">The photo is read in this browser and never uploaded. This checks the photo, not your hair.</p>
      </div>
      <div className={s.result} aria-live="polite">
        {result ? (
          <>
            <p className={s.headline}>{bad ? "Worth taking again" : "Good to keep"}</p>
            <ul className={s.checks}>
              {result.lines.map((line) => (
                <li key={line.title} data-ok={line.ok || undefined}>
                  <svg width="26" height="26" viewBox="0 0 26 26" fill="none" stroke="currentColor" strokeWidth="2.4" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
                    {line.ok ? <path d="M6 13.5 11 18.5 20 8" /> : <path d="M13 6.5v8M13 19.2v.1" />}
                  </svg>
                  <div>
                    <strong>
                      {line.title}
                      <span className="sr">{line.ok ? ": fine" : ": needs work"}</span>
                    </strong>
                    <p>{line.text}</p>
                  </div>
                </li>
              ))}
            </ul>
            {bad > 0 && <p className="note">It’s your photo and your call. A dark or soft photo still beats no photo.</p>}
          </>
        ) : (
          <p className={s.empty}>Choose a hair photo to see whether its light, focus and size will hold up next to a later one.</p>
        )}
      </div>
    </div>
  );
}
