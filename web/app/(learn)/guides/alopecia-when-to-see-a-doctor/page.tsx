import Link from "next/link";
import { Guide, Row, Table } from "@/components/learn/parts";
import s from "@/components/learn/learn.module.css";
import { learnMetadata } from "@/lib/learn";

const slug = "alopecia-when-to-see-a-doctor";
export const metadata = learnMetadata("guides", slug);

export default function Page() {
  return (
    <Guide
      slug={slug}
      lede="Alopecia is simply the medical word for hair loss, all of it or part of it. It isn’t one disease. Some kinds pass by themselves, some are slow, and some need care soon."
      picture={
        <ul className={s.spans}>
          <li>
            <strong>Sudden</strong>
            <span>get it checked soon</span>
          </li>
          <li>
            <strong>Patchy</strong>
            <span>get it checked soon</span>
          </li>
          <li>
            <strong>Painful, itchy, scaly</strong>
            <span>get it checked soon</span>
          </li>
          <li>
            <strong>Slow and even</strong>
            <span>track it, and ask when you like</span>
          </li>
        </ul>
      }
      sources={["medline", "signs", "shedding", "causes", "male", "female", "diagnosis"]}
    >
      <Row title="The common kinds">
        <Table
          caption="How they usually look"
          heads={["Kind", "What you may see", "What often happens"]}
          rows={[
            ["Pattern hair loss (androgenetic alopecia)", "A receding hairline, a thin crown or a wider part, slowly over years", "It tends to go on. Treating it is a choice"],
            ["Heavy shedding (telogen effluvium)", "Much more hair falling out all over, a few months after stress, illness or childbirth", "It often stops by itself, with fullness back in 6 to 9 months"],
            ["Alopecia areata", "Bald patches, sometimes in the beard or eyebrows too", "It varies. See a dermatologist"],
            ["Traction alopecia", "Loss where tight hairstyles pull", "It can become permanent. Loosen the style early"],
            ["Scalp infection or disease", "Itching, pain, redness, scaling or pus", "It needs treatment from a doctor"],
          ]}
        />
        <p>This table is for finding the right words, not for diagnosing yourself. Different kinds can look alike.</p>
      </Row>

      <Row title="See a doctor soon if">
        <ul>
          <li>A bald patch appears within a day or two, or hair comes out in clumps.</li>
          <li>Your scalp burns, itches, hurts, scales or shows pus.</li>
          <li>You’re losing hair fast, or in your teens or twenties.</li>
          <li>You also lose eyebrows or beard hair in spots.</li>
          <li>You also gain weight, feel weak, tired or always cold, or your periods have changed.</li>
          <li>It started after a new medicine. Ask the doctor who prescribed it, and don’t stop it on your own first.</li>
        </ul>
      </Row>

      <Row title="What happens there">
        <p>
          Usually a talk and a look are enough. The doctor asks how long it has been going on and whether it came on
          quickly, looks at your scalp and may gently pull on some hair. If a disease, an infection, hormones or a lack of
          something could be behind it, a blood test or a small scalp sample may follow.
        </p>
      </Row>

      <Row title="What to bring">
        <ul>
          <li>Photos with dates, from the same angles.</li>
          <li>The month you first noticed it, and what happened in the months before that.</li>
          <li>Every medicine and supplement you take.</li>
          <li>What you have already tried, and for how long.</li>
          <li>Who else in your family has lost hair.</li>
        </ul>
        <p>
          <Link href="/guides/hair-loss-tracker">How to track hair loss</Link> shows a simple way to collect this.
        </p>
      </Row>

      <Row title="If it’s hereditary">
        <p>
          You don’t have to treat it. If you want to, sooner is better: the American Academy of Dermatology says treatment
          works better the earlier it starts. A doctor can tell you which options fit your health, and what they can’t do.
        </p>
      </Row>

      <Row title="A word on supplements">
        <p>
          The American Academy of Dermatology advises taking biotin, iron or zinc for hair only when a blood test shows
          that you’re low on it.
        </p>
      </Row>
    </Guide>
  );
}
