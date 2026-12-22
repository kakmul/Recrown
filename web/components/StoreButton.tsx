import { site } from "@/lib/site";
import s from "./StoreButton.module.css";

/** The way to the app: a button once `site.appStoreUrl` is set, a plain notice until then. */
export function StoreButton({ compact = false, tone = "cream" }: { compact?: boolean; tone?: "cream" | "evergreen" }) {
  if (!site.appStoreUrl) {
    return (
      <span className={[s.soon, compact && s.compactSoon].filter(Boolean).join(" ")}>
        <i aria-hidden="true" />
        {compact ? "Coming soon" : "Coming soon to the App Store"}
      </span>
    );
  }
  return (
    <a className={[s.button, s[tone], compact && s.compact].filter(Boolean).join(" ")} href={site.appStoreUrl}>
      {compact ? "Get the app" : "Download on the App Store"}
    </a>
  );
}
