import Link from "next/link";
import type { ReactNode } from "react";
import { Foot } from "@/components/Foot";
import { Mark } from "@/components/Mark";
import { StoreButton } from "@/components/StoreButton";
import s from "@/components/learn/learn.module.css";

/** The guides and the free tools. */
export default function LearnLayout({ children }: { children: ReactNode }) {
  return (
    <>
      <header className={s.header}>
        <Link className={s.brand} href="/">
          <Mark size={28} />
          Recrown
        </Link>
        <nav aria-label="Guides and tools">
          <Link href="/guides">Guides</Link>
          <Link href="/tools">Free tools</Link>
        </nav>
        <StoreButton compact />
      </header>
      <main className={s.main}>{children}</main>
      <footer>
        <div className={s.app}>
          <h2>Keep the record in one place.</h2>
          <div>
            <p className="lede">
              Recrown is an iPhone hair loss tracker. Five guided photos become a dated record you can compare, stored on
              your iPhone. Your first scan is free, and there’s no account to make.
            </p>
            <StoreButton />
          </div>
        </div>
        <Foot />
      </footer>
    </>
  );
}
