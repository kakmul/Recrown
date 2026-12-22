import Link from "next/link";
import { contactReady, site } from "@/lib/site";
import { Mark } from "./Mark";
import s from "./Foot.module.css";

/** The last strip of every page: what Recrown doesn't do, and the legal links. */
export function Foot({ note }: { note?: string }) {
  return (
    <div className={s.foot}>
      <p className={s.brand}>
        <Mark size={26} />
        Recrown
      </p>
      <p className="note">
        Recrown keeps a photo record. It doesn’t measure hair density, and it doesn’t diagnose or treat any condition.
        {note && ` ${note}`}
      </p>
      <nav aria-label="More pages">
        <Link href="/guides">Guides</Link>
        <Link href="/tools">Free tools</Link>
        {contactReady && <Link href="/privacy">Privacy</Link>}
        <a href={site.termsUrl}>Terms of use</a>
        {contactReady && <Link href="/support">Support</Link>}
      </nav>
      <p className={`note ${s.legal}`}>© 2026 Recrown. iPhone and App Store are trademarks of Apple Inc.</p>
    </div>
  );
}
