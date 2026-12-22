import Link from "next/link";
import type { ReactNode } from "react";
import { Foot } from "@/components/Foot";
import { Mark } from "@/components/Mark";
import { contactReady } from "@/lib/site";
import s from "./help.module.css";

/** The plain pages: privacy and support. */
export default function HelpLayout({ children }: { children: ReactNode }) {
  return (
    <>
      <header className={s.header}>
        <Link className={s.brand} href="/">
          <Mark size={28} />
          Recrown
        </Link>
        <nav aria-label="Help pages">
          <Link href="/privacy">Privacy</Link>
          <Link href="/support">Support</Link>
        </nav>
      </header>
      {!contactReady && (
        <p className={s.draft}>
          Draft: the contact email hasn’t been added yet. Until it is, this page isn’t linked from the site and asks
          search engines to skip it.
        </p>
      )}
      <main className={s.main}>{children}</main>
      <footer>
        <Foot />
      </footer>
    </>
  );
}
