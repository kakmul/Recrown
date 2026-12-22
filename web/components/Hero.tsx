import Link from "next/link";
import { site } from "@/lib/site";
import { StoreButton } from "./StoreButton";
import s from "./Hero.module.css";

export function Hero() {
  return (
    <div className={s.copy}>
      <h1 className={s.title}>See what the mirror can’t.</h1>
      <p className={`lede ${s.lede}`}>
        Recrown is a hair loss tracker for iPhone. Five guided photos become a 3D model of your head and a dated record
        of your hair. Your first scan is free, with no account to create.
      </p>
      <div className={s.actions}>
        {site.appStoreUrl && <StoreButton />}
        <Link className={site.appStoreUrl ? s.more : s.lead} href="#how">
          See how a scan works
        </Link>
        {!site.appStoreUrl && <StoreButton />}
      </div>
    </div>
  );
}
