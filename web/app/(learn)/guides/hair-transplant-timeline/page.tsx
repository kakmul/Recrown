import Link from "next/link";
import { Guide, Row, Stages } from "@/components/learn/parts";
import s from "@/components/learn/learn.module.css";
import { learnMetadata } from "@/lib/learn";

const slug = "hair-transplant-timeline";
export const metadata = learnMetadata("guides", slug);

export default function Page() {
  return (
    <Guide
      slug={slug}
      lede="After a hair transplant, the new hair falls out before it grows. That surprises a lot of people. Here is the usual order of things, and when it’s fair to judge the result."
      picture={
        <ul className={s.spans}>
          <li>
            <strong>Week 2 to 8</strong>
            <span>transplanted hair falls out</span>
          </li>
          <li>
            <strong>Month 3</strong>
            <span>may look thinner than before</span>
          </li>
          <li>
            <strong>Month 6 to 9</strong>
            <span>most people see results</span>
          </li>
          <li>
            <strong>Month 12</strong>
            <span>the full result, for some</span>
          </li>
        </ul>
      }
      sources={["transplant", "cleveland"]}
    >
      <Row title="The usual timeline">
        <Stages
          items={[
            {
              when: "The first days",
              what: "Cleveland Clinic describes bandages off after a day, a first careful wash on day two, and light work after three to five days. Your surgeon’s own instructions come first.",
            },
            { when: "Day 10 to week 3", what: "Stitches, if you have them, come out after about 10 days. Exercise waits until about three weeks." },
            {
              when: "Weeks 2 to 8",
              what: "The transplanted hair falls out. The American Academy of Dermatology calls this normal. The hair is expected to grow back.",
            },
            { when: "Month 3", what: "Your hair may look thinner than it did before the surgery. This is the hardest month to be patient." },
            { when: "Months 6 to 9", what: "Most patients see results." },
            { when: "Month 12", what: "Some people need this long. Cleveland Clinic also says up to a year for the full result." },
          ]}
        />
      </Row>

      <Row title="Take your “before” before">
        <p>
          In a year you won’t remember exactly how your hair looked. Take a full set in the week before surgery: front, both
          sides, top and back. Include the back even if nothing is planned there, because that’s often where the
          transplanted hair is taken from.
        </p>
        <p>Use dry hair and the light you’ll have at home later. Clinic photos are useful, but you can’t repeat their setup.</p>
      </Row>

      <Row title="Photo days that make sense">
        <ul>
          <li>The week before surgery.</li>
          <li>Once your surgeon says the scalp has healed.</li>
          <li>Month 3, as a low point to compare with. Don’t judge the result by it.</li>
          <li>Months 6, 9 and 12.</li>
        </ul>
        <p>
          The <Link href="/tools/hair-transplant-timeline-calculator">transplant timeline calculator</Link> turns your
          surgery date into these days, and the{" "}
          <Link href="/tools/before-and-after-hair-photos">before and after tool</Link> puts any two of them next to each
          other.
        </p>
      </Row>

      <Row title="The rest of your hair keeps changing">
        <p>
          A transplant moves hair. It doesn’t stop the hair around it from thinning. That’s why it helps to keep all five
          views going after the first year, and to ask your surgeon whether you should also use a treatment.
        </p>
      </Row>

      <Row title="When to call your surgeon">
        <p>
          Don’t use a timeline from the internet to decide whether something is wrong. Call the clinic about growing pain,
          swelling, redness, bleeding, pus or a fever, and about anything else that worries you. They know what was done and
          what your healing should look like.
        </p>
      </Row>
    </Guide>
  );
}
