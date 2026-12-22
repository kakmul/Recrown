"use client";

import Image from "next/image";
import { useEffect, useRef, useState } from "react";
import { angles } from "@/lib/site";
import type { HeadStage, Place } from "./HeadStage";
import { Mark } from "./Mark";
import s from "./Journey.module.css";

const steps = [
  ...angles.map((angle) => ({ id: angle.id as string, title: angle.title, shows: angle.shows, detail: angle.how as string })),
  {
    id: "model",
    title: "Your 3D model",
    shows: "Ready in a few minutes",
    detail: "Turn it, zoom in, look closer. Try it: drag the head.",
  },
];

const clamp = (v: number) => Math.min(1, Math.max(0, v));
const smooth = (t: number) => t * t * (3 - 2 * t);

/** Narrow and squarish screens, where the words go under the head instead of beside it. */
const STACKED = "(max-width: 900px), (max-aspect-ratio: 11/10)";

/** Where the head goes on this screen: large beside the headline, then inside the finder. */
function places(w: number, h: number): { hero: Place; scan: Place } {
  if (!window.matchMedia(STACKED).matches) {
    const size = Math.min(h * 0.62, w * 0.44);
    const scan = Math.min(h * 0.46, w * 0.34);
    return {
      hero: { x: w * 0.7, y: h * 0.47, height: size },
      scan: { x: w * 0.7, y: h * 0.42, height: scan },
    };
  }
  return {
    hero: { x: w * 0.54, y: h * 0.27, height: Math.min(h * 0.33, w * 0.78) },
    scan: { x: w * 0.5, y: h * 0.415, height: Math.min(h * 0.28, w * 0.64) },
  };
}

/**
 * The first screen and the scan that follows it, sharing one 3D head. The head stays put
 * while the page scrolls over it, turning to each of the five views in the order the app
 * takes them.
 */
export function Journey({ children }: { children: React.ReactNode }) {
  const root = useRef<HTMLDivElement>(null);
  const canvas = useRef<HTMLCanvasElement>(null);
  const scan = useRef<HTMLElement>(null);
  const [state, setState] = useState<"waiting" | "ready" | "failed">("waiting");
  const [taken, setTaken] = useState(0);
  const [step, setStep] = useState(0);

  useEffect(() => {
    const rootEl = root.current!;
    const canvasEl = canvas.current!;
    const scanEl = scan.current!;
    const still = window.matchMedia("(prefers-reduced-motion: reduce)").matches;
    let stage: HeadStage | undefined;
    let gone = false;
    let ticking = 0;

    const read = () => {
      const h = canvasEl.clientHeight || 1;
      const hero = clamp(-rootEl.getBoundingClientRect().top / (h * 0.85));
      const box = scanEl.getBoundingClientRect();
      const along = clamp(-box.top / Math.max(1, box.height - h)) * steps.length;
      const part = Math.min(steps.length - 1, Math.floor(along));
      // Each part first turns the head to its view, then holds it there.
      const turned = part === 0 ? 0 : part - 1 + smooth(clamp((along - part) / 0.5));
      stage?.setProgress(hero, turned);
      setStep(Math.round(turned));
      setTaken(hero < 0.97 ? 0 : Math.min(5, Math.floor(turned + 0.06) + 1));
      rootEl.style.setProperty("--finder", String(hero >= 0.9 && turned < 4.4 ? 1 : 0));
    };

    const onScroll = () => {
      if (ticking) return;
      ticking = requestAnimationFrame(() => {
        ticking = 0;
        read();
      });
    };

    const measure = () => {
      const w = canvasEl.clientWidth;
      const h = canvasEl.clientHeight;
      if (!w || !h) return;
      const { hero, scan: spot } = places(w, h);
      rootEl.style.setProperty("--x", `${spot.x}px`);
      rootEl.style.setProperty("--y", `${spot.y}px`);
      rootEl.style.setProperty("--head", `${spot.height}px`);
      stage?.resize(w, h, hero, spot);
      read();
    };

    // The head only draws while some of it can be on screen.
    const seen = new IntersectionObserver(([entry]) => {
      if (entry.isIntersecting) stage?.start();
      else stage?.stop();
    });
    const sized = new ResizeObserver(measure);
    sized.observe(canvasEl);
    window.addEventListener("scroll", onScroll, { passive: true });

    import("./HeadStage")
      .then(async ({ HeadStage }) => {
        if (gone) return;
        stage = new HeadStage(canvasEl, still);
        stage.onReady = () => setState("ready");
        measure();
        seen.observe(rootEl);
        await stage.load("/models/head.glb");
      })
      .catch(() => {
        // No WebGL, or the model never arrived: a picture stands in.
        if (!gone) setState("failed");
      });

    let pointer: { id: number; x: number; y: number } | undefined;
    const down = (e: PointerEvent) => {
      if (e.button !== 0) return;
      pointer = { id: e.pointerId, x: e.clientX, y: e.clientY };
      canvasEl.setPointerCapture(e.pointerId);
      stage?.grab();
    };
    const move = (e: PointerEvent) => {
      if (pointer?.id !== e.pointerId) return;
      stage?.turn(e.clientX - pointer.x, e.clientY - pointer.y);
      pointer = { id: e.pointerId, x: e.clientX, y: e.clientY };
    };
    const up = (e: PointerEvent) => {
      if (pointer?.id !== e.pointerId) return;
      pointer = undefined;
      stage?.release();
    };
    canvasEl.addEventListener("pointerdown", down);
    canvasEl.addEventListener("pointermove", move);
    canvasEl.addEventListener("pointerup", up);
    canvasEl.addEventListener("pointercancel", up);

    return () => {
      gone = true;
      cancelAnimationFrame(ticking);
      seen.disconnect();
      sized.disconnect();
      window.removeEventListener("scroll", onScroll);
      canvasEl.removeEventListener("pointerdown", down);
      canvasEl.removeEventListener("pointermove", move);
      canvasEl.removeEventListener("pointerup", up);
      canvasEl.removeEventListener("pointercancel", up);
      stage?.dispose();
    };
  }, []);

  /** Scrolls to where a step is held. */
  const go = (index: number) => {
    const el = scan.current!;
    const top = el.getBoundingClientRect().top + window.scrollY;
    const room = el.offsetHeight - window.innerHeight;
    window.scrollTo({ top: top + (room * (index + (index ? 0.7 : 0.3))) / steps.length });
  };

  return (
    <div ref={root} className={s.journey} id="top">
      <div className={s.track}>
        <div className={s.stage}>
          {/* The mark holds the head's place until the model is here to take over from it. */}
          <span className={s.waiting} data-state={state}>
            <Mark />
          </span>
          <canvas ref={canvas} className={s.canvas} data-state={state} aria-hidden="true" />
          {state === "failed" && (
            // eslint-disable-next-line @next/next/no-img-element
            <img className={s.standIn} src="/scan/head-front.webp" alt="" width={900} height={1200} />
          )}
          <div className={s.finder} aria-hidden="true">
            <i />
            <i />
            <i />
            <i />
            {taken > 0 && <b key={taken} />}
          </div>
        </div>
      </div>

      <section className={s.hero}>
        {children}
        <p className={`note ${s.sample}`}>Example 3D model.{state !== "failed" && " Drag to turn it."}</p>
      </section>

      <section ref={scan} className={s.scan} id="how" aria-labelledby="how-title">
        <div className={s.panel}>
          <div className={s.words}>
            <h2 id="how-title">Five photos. Every angle.</h2>
            <ol className={s.steps}>
              {steps.map((item, index) => (
                <li key={item.id} data-active={index === step || undefined} data-done={index < step || undefined}>
                  <button type="button" onClick={() => go(index)} aria-current={index === step ? "step" : undefined}>
                    <span className={s.stepTitle}>{item.title}</span>
                    <span className={s.stepShows}>{item.shows}</span>
                  </button>
                  <div className={s.detail}>
                    <p>{item.detail}</p>
                  </div>
                </li>
              ))}
            </ol>
          </div>
          <ul className={s.tray} aria-hidden="true">
            {angles.map((angle, index) => (
              <li key={angle.id} data-taken={index < taken || undefined}>
                <span className={s.shot}>
                  <Image src={`/scan/latest/${angle.id}.webp`} alt="" fill sizes="140px" />
                </span>
                {angle.short}
              </li>
            ))}
          </ul>
        </div>
      </section>
    </div>
  );
}
