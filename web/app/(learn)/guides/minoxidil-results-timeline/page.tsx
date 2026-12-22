import Link from "next/link";
import { Guide, Row, Stages } from "@/components/learn/parts";
import s from "@/components/learn/learn.module.css";
import { learnMetadata } from "@/lib/learn";

const slug = "minoxidil-results-timeline";
export const metadata = learnMetadata("guides", slug);

export default function Page() {
  return (
    <Guide
      slug={slug}
      lede="Minoxidil is slow, and the first weeks can look like it’s making things worse. Knowing the usual timeline helps you not to quit too early, and not to wait too long before you ask a doctor."
      picture={
        <ul className={s.spans}>
          <li>
            <strong>First 2 weeks</strong>
            <span>shedding may rise</span>
          </li>
          <li>
            <strong>Month 2</strong>
            <span>the earliest results</span>
          </li>
          <li>
            <strong>Month 4</strong>
            <span>time to check in</span>
          </li>
          <li>
            <strong>Month 6 to 12</strong>
            <span>when dermatologists judge it</span>
          </li>
        </ul>
      }
      note="For minoxidil 5% foam for men. Other products differ."
      sources={["label", "male", "female", "diagnosis"]}
    >
      <Row title="Men’s 5% foam, by the label">
        <p>These points come from the drug label of an over-the-counter minoxidil 5% foam for men, used twice a day.</p>
        <Stages
          items={[
            {
              when: "Weeks 1 and 2",
              what: "Hair loss may increase for a short time. If it goes on after two weeks, the label says to see your doctor.",
            },
            { when: "Month 2", what: "The earliest point at which results may show." },
            {
              when: "Month 4",
              what: "Some men need at least this long. If you see nothing after four months, the label says to stop and ask your doctor.",
            },
            { when: "After that", what: "If it works, you keep using it. Stop, and the regrown hair is lost in three to four months." },
          ]}
        />
      </Row>

      <Row title="Why other sources say 6 to 12 months">
        <p>
          The American Academy of Dermatology gives it more time: up to 6 to 12 months to see results. The label tells you
          when to check in with a doctor, and dermatologists describe how long the full answer can take. If you’re at month
          four and unsure, that’s a good question to bring to one, together with your photos.
        </p>
      </Row>

      <Row title="Minoxidil for women">
        <p>
          The men’s 5% foam label says women shouldn’t use that product. Others are approved for women. For those, the
          American Academy of Dermatology describes a temporary rise in shedding for the first two to eight weeks, and says
          to use it for about 6 to 12 months before judging it. Ask a doctor first if you’re pregnant or breastfeeding: the
          label says minoxidil may be harmful then.
        </p>
      </Row>

      <Row title="Finasteride, if you take both">
        <p>
          Finasteride is a prescription pill for men. The American Academy of Dermatology says results start to show in
          about six months, and that it slowed further hair loss in about 80% to 90% of the men who took it. Hair loss
          returns once you stop. It can have side effects, including sexual ones, so talk those through with the doctor who
          prescribes it.
        </p>
      </Row>

      <Row title="What the label doesn’t promise">
        <ul>
          <li>It’s meant for the top of the scalp, not for frontal baldness or a receding hairline.</li>
          <li>For some people it doesn’t work.</li>
          <li>Using more, or using it more often, doesn’t improve results.</li>
        </ul>
      </Row>

      <Row title="How to track minoxidil progress">
        <ul>
          <li>Take your first photos before the first dose. You can’t go back for them.</li>
          <li>Repeat them once a month, at the same angle and with dry hair.</li>
          <li>Tick off every day you use it. At month four you’ll know whether you gave it a fair try.</li>
          <li>Expect the photos from the first weeks to look worse, and don’t judge by those.</li>
        </ul>
        <p>
          Enter your start date in the <Link href="/tools/minoxidil-timeline-calculator">minoxidil timeline calculator</Link>{" "}
          to see these moments as real dates, or print a chart with the{" "}
          <Link href="/tools/hair-routine-planner">hair routine planner</Link>.
        </p>
      </Row>

      <Row title="Stop and get help">
        <p>
          The label says to stop and ask a doctor if you get chest pain, a rapid heartbeat, faintness or dizziness. If you
          have heart disease, ask a doctor before you start. Always follow the leaflet of the product you have, because
          strengths and instructions differ.
        </p>
      </Row>
    </Guide>
  );
}
