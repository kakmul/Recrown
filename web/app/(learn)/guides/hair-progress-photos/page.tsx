import Link from "next/link";
import { Example, Guide, Row } from "@/components/learn/parts";
import s from "@/components/learn/learn.module.css";
import { learnMetadata } from "@/lib/learn";
import { angles } from "@/lib/site";

const slug = "hair-progress-photos";
export const metadata = learnMetadata("guides", slug);

export default function Page() {
  return (
    <Guide
      slug={slug}
      lede="A good progress photo isn’t a flattering one. It’s one you can repeat. Keep the light, the spot and your hair the same, and whatever is left to change between two photos is your hair."
      picture={
        <>
          <Example opening view="top" alt="Example head photographed from above, showing the crown" />
          <Example opening scan="latest" view="top" alt="The same example head from above three months later, thinner at the crown" />
        </>
      }
      note="Example images: the top view, three months apart."
      sources={["signs"]}
    >
      <div className={s.angles}>
        {angles.map((angle) => (
          <div key={angle.id}>
            <Example view={angle.id} alt={`Example photo: ${angle.title.toLowerCase()}`} />
            <strong>{angle.title}</strong>
            <span>{angle.how}</span>
          </div>
        ))}
      </div>

      <Row title="Keep these the same">
        <ul>
          <li>The spot. Stand on the same tile, facing the same wall.</li>
          <li>The light. A window in front of you is best. Avoid a lamp right above your head.</li>
          <li>The time of day, if you use daylight.</li>
          <li>The distance. An arm’s length works, with your whole head in the frame.</li>
          <li>Your hair: dry, clean, no product, worn the way you usually wear it.</li>
          <li>The camera. Use the same lens, with no zoom, filter or portrait mode.</li>
        </ul>
      </Row>

      <Row title="How to do it alone">
        <p>
          Front and sides are easy. For the top and the back, set the timer to 5 or 10 seconds, hold the phone above or
          behind your head and keep still. Take three and keep the sharpest. The back camera takes better photos than the
          front one, and a mirror behind the phone lets you see the frame.
        </p>
        <p>
          Not sure a photo is good enough? The <Link href="/tools/hair-photo-check">hair photo check</Link> looks at its
          light, focus and size in your browser.
        </p>
      </Row>

      <Row title="Show the places that change">
        <ul>
          <li>Lift your hair off your forehead for the front view, so the hairline and temples are visible.</li>
          <li>If you wear a part, take one photo straight down the part line. A widening part is an early sign for many women.</li>
          <li>For the crown, tilt your chin down a little and hold the phone flat above you.</li>
        </ul>
      </Row>

      <Row title="Before you compare">
        <p>
          Put the first photo next to the latest one, at the same size, with your ears or eyebrows at the same height. The{" "}
          <Link href="/tools/before-and-after-hair-photos">before and after tool</Link> lets you move and zoom each photo
          until they match, then slide between them.
        </p>
        <p>
          If one photo is brighter, wetter or shorter-haired than the other, don’t draw a conclusion from that pair. Take
          the next one with more care.
        </p>
      </Row>

      <Row title="Where to keep them">
        <p>
          Photos of your head are personal. An album on your phone is enough if you name each set by date. If you use an
          app, check where the photos are sent and how you delete them before you add the first one.
        </p>
      </Row>
    </Guide>
  );
}
