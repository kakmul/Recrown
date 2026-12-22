import Link from "next/link";
import { Example, Guide, Row } from "@/components/learn/parts";
import { learnMetadata } from "@/lib/learn";

const slug = "receding-hairline";
export const metadata = learnMetadata("guides", slug);

export default function Page() {
  return (
    <Guide
      slug={slug}
      lede="One look can’t answer that. A receding hairline is a change over time, so you need two photos of the same hairline, taken months apart in the same light. Here is what to look for and how to take them."
      picture={
        <>
          <Example opening view="front" alt="Example hairline, first photo" />
          <Example opening scan="latest" view="front" alt="The same example hairline three months later, further back" />
        </>
      }
      note="Example images: the same head, three months apart."
      sources={["medlineMale", "medline", "male", "female", "label"]}
    >
      <Row title="What recession looks like">
        <p>
          In male pattern baldness the hairline moves back gradually and forms an “M” shape, according to MedlinePlus. The
          hair at the temples goes first and the middle holds on longer. Many people also thin at the crown, so check{" "}
          <Link href="/guides/thinning-hair-crown">the top of your head</Link> too.
        </p>
        <p>
          It’s common. The American Academy of Dermatology says that by age 50, more than half of white men have a visible
          sign such as thinning, a receding hairline or balding. Women can lose hair near the temples as well, though a
          wider part is usually the earlier sign.
        </p>
      </Row>

      <Row title="A high hairline isn’t a receding one">
        <p>
          Some people have always had a high forehead or uneven temples. What matters is movement. Find an old photo with
          your hair pulled back, such as a passport picture, and compare it with a new one. If the line hasn’t moved in
          years, that’s simply where your hairline is.
        </p>
      </Row>

      <Row title="How to photograph your hairline">
        <ul>
          <li>Lift all your hair off your forehead with a hand or a band.</li>
          <li>Hold the camera level with your hairline, not below your chin. A tilt changes how high a forehead looks.</li>
          <li>Keep your face relaxed. Raised eyebrows shorten the forehead.</li>
          <li>Take the front, then each temple from the side.</li>
          <li>Use soft light from the front. Light from above hides fine hairs along the edge.</li>
        </ul>
        <p>
          Repeat once a month. If you like a number, measure from the spot between your eyebrows straight up to the first
          full row of hair, with the same tape each time.
        </p>
      </Row>

      <Row title="Before you buy minoxidil for it">
        <p>
          The label on over-the-counter minoxidil 5% foam for men says it’s for the top of the scalp. It says the foam is
          not intended for frontal baldness or a receding hairline. If your hairline is what bothers you, ask a doctor
          which options fit.
        </p>
        <p>
          You also don’t have to treat male pattern hair loss at all. It’s a choice, and some people prefer to keep an eye
          on it.
        </p>
      </Row>

      <Row title="When to see a doctor">
        <p>
          MedlinePlus suggests getting checked if you’re losing hair in an unusual pattern, losing it fast, or losing it
          early, in your teens or twenties. The same goes for pain, itching, redness or scaling. More signs are in{" "}
          <Link href="/guides/alopecia-when-to-see-a-doctor">when to see a doctor</Link>.
        </p>
      </Row>
    </Guide>
  );
}
