import Link from "next/link";
import { Guide, Row, Table } from "@/components/learn/parts";
import s from "@/components/learn/learn.module.css";
import { learnMetadata } from "@/lib/learn";

const slug = "hair-growth-tracker";
export const metadata = learnMetadata("guides", slug);

export default function Page() {
  return (
    <Guide
      slug={slug}
      lede="“Growth” means two things: longer hair, and more of it. Length you can measure with a tape in a minute. Coverage takes photos and months. Track them separately and both get easier to read."
      picture={
        <ul className={s.spans}>
          <li>
            <strong>0.2 to 0.7 in</strong>
            <span>average growth in a month</span>
          </li>
          <li>
            <strong>1 to 4 in</strong>
            <span>what that adds up to in half a year</span>
          </li>
          <li>
            <strong>6 to 12 months</strong>
            <span>before many treatments can be judged</span>
          </li>
        </ul>
      }
      sources={["growth", "label", "male", "female", "transplant", "shedding"]}
    >
      <Row title="Track length with a tape">
        <p>
          Medical News Today puts average growth at 0.5 to 1.7 centimeters a month, or about 0.2 to 0.7 inches. The label
          on a common minoxidil foam says half an inch to an inch. Yours will have its own pace, so measure it:
        </p>
        <ul>
          <li>Choose one spot, such as just above an ear or the middle of your fringe.</li>
          <li>Hold a small section straight, without stretching it, and measure from scalp to tip.</li>
          <li>Do it once a month and write down every trim, or a haircut will look like hair that stopped growing.</li>
        </ul>
        <p>
          To see how long a certain length may take, try the{" "}
          <Link href="/tools/hair-growth-calculator">hair growth calculator</Link>.
        </p>
      </Row>

      <Row title="Track coverage with photos">
        <p>
          Regrowth starts as short hairs that are hard to see at first. That’s why a mirror check every morning tells you
          little, and a photo from three months ago tells you more. Use the same five angles, the same light and dry hair.
          The guide to <Link href="/guides/hair-progress-photos">hair progress photos</Link> covers the setup.
        </p>
      </Row>

      <Row title="How long to give it">
        <Table
          caption="When change usually shows"
          heads={["What happened", "When to look", "Who says so"]}
          rows={[
            ["Minoxidil 5% foam for men", "2 months at the earliest, 4 or more for some", "The drug label"],
            ["Minoxidil in general", "Up to 6 to 12 months", "American Academy of Dermatology"],
            ["Finasteride", "About 6 months", "American Academy of Dermatology"],
            ["Hair transplant", "6 to 9 months, 12 for some", "American Academy of Dermatology"],
            ["Shedding after stress or illness", "6 to 9 months to regain fullness", "American Academy of Dermatology"],
          ]}
        />
        <p>
          These are the usual ranges, not a promise. Some people see nothing from a treatment, and the sources say that
          too. Ask your doctor when to judge yours.
        </p>
      </Row>

      <Row title="What fools a growth tracker">
        <ul>
          <li>Light from behind or above, which makes hair look thinner than light from the front.</li>
          <li>Wet or oily hair, which clumps together and shows more scalp.</li>
          <li>A different length. Short hair and long hair cover the same scalp differently.</li>
          <li>Powders, fibers and styling products.</li>
        </ul>
      </Row>

      <Row title="What to keep next to the photos">
        <p>
          The date you started each treatment, and the days you missed it. Six months later that is what lets you ask a
          fair question: did it not work, or did I not use it? A{" "}
          <Link href="/guides/hair-routine-journal">hair routine and journal</Link> keeps that part simple.
        </p>
        <p>No tracker makes hair grow, and none can predict whether yours will. It gives you an honest before.</p>
      </Row>
    </Guide>
  );
}
