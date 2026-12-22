import Link from "next/link";
import { Shelf } from "@/components/learn/parts";
import { pageMetadata, guides } from "@/lib/learn";
import s from "@/components/learn/learn.module.css";

export const metadata = pageMetadata(
  "/guides",
  "Hair Loss and Hair Growth Guides",
  "Plain guides to tracking hair loss and hair growth: progress photos, hairline, crown, minoxidil, transplants, routines and hair scanners.",
);

export default function Guides() {
  return (
    <>
      <div className={s.open}>
        <h1>Hair guides, with sources.</h1>
        <p className="lede">
          How to watch your hair without guessing. Every medical fact links to where it comes from, and none of these pages promises that your hair will grow.
        </p>
        <Shelf kind="guides" slugs={guides.map((page) => page.slug)} />
      </div>
      <div className={`band ${s.other}`}>
        <p className="lede">Rather do than read?</p>
        <Link href="/tools">See the free tools</Link>
      </div>
    </>
  );
}
