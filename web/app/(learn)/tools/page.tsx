import Link from "next/link";
import { Shelf } from "@/components/learn/parts";
import { pageMetadata, tools } from "@/lib/learn";
import s from "@/components/learn/learn.module.css";

export const metadata = pageMetadata(
  "/tools",
  "Free Hair Tools: Calculators, Photo Tools and Planners",
  "Free hair tools with no sign-up: before and after photos, photo check, hair calendar, growth calculator, minoxidil and transplant timelines.",
);

export default function Tools() {
  return (
    <>
      <div className={s.open}>
        <h1>Free hair tools.</h1>
        <p className="lede">
          No sign-up, nothing to install and nothing locked at the end. The tools run in your browser, so the photos and dates you enter stay on your device.
        </p>
        <Shelf kind="tools" slugs={tools.map((page) => page.slug)} />
      </div>
      <div className={`band ${s.other}`}>
        <p className="lede">Want the reasons behind them?</p>
        <Link href="/guides">Read the guides</Link>
      </div>
    </>
  );
}
