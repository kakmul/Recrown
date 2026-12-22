import Link from "next/link";
import { Mark } from "./Mark";
import { StoreButton } from "./StoreButton";
import s from "./Header.module.css";

const links = [
  ["#how", "How it works"],
  ["#compare", "Compare"],
  ["#routine", "Routine"],
  ["#pricing", "Pricing"],
  ["#questions", "Questions"],
  ["/guides", "Guides"],
  ["/tools", "Free tools"],
];

/** The section links are Next's own: after a plain `#` link, Back from another page shows the wrong one. */
export function Header() {
  return (
    <header className={s.header}>
      <Link className={s.brand} href="#top">
        <Mark size={28} className={s.mark} />
        Recrown
      </Link>
      <nav className={s.nav} aria-label="Main">
        {links.map(([href, label]) => (
          <Link key={href} href={href}>
            {label}
          </Link>
        ))}
      </nav>
      <StoreButton compact />
    </header>
  );
}
