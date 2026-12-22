import Image from "next/image";
import { Foot } from "./Foot";
import { StoreButton } from "./StoreButton";
import s from "./Closing.module.css";

const screens = [
  { src: "/app/routine.webp", alt: "The Routine tab: today’s treatments and a calendar of past days" },
  { src: "/app/scan.webp", alt: "A finished scan: the front photo large, with its date and the other photos below" },
  { src: "/app/progress.webp", alt: "The Progress tab: the first and latest scan next to each other" },
];

export function Closing() {
  return (
    <footer className={s.closing}>
      <div className={s.call}>
        <h2>Take your crown back.</h2>
        <p className="lede">It starts with a clear “before”. Five photos, a couple of minutes.</p>
        <StoreButton />
      </div>
      <div className={s.phones}>
        {screens.map((screen) => (
          <Image key={screen.src} src={screen.src} alt={screen.alt} width={820} height={1660} sizes="(max-width: 700px) 62vw, 380px" />
        ))}
      </div>
      <Foot note="App screens show example data." />
    </footer>
  );
}
