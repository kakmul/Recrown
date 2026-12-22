import Image from "next/image";
import Link from "next/link";
import { Guide, Row, Table } from "@/components/learn/parts";
import s from "@/components/learn/learn.module.css";
import { learnMetadata } from "@/lib/learn";

const slug = "hair-routine-journal";
export const metadata = learnMetadata("guides", slug);

export default function Page() {
  return (
    <Guide
      slug={slug}
      lede="Most treatments for hair loss only work while you keep using them. A hair routine makes that easier, and a short hair journal tells you months later what you really did."
      picture={
        <div className={s.phone}>
          <Image
            src="/app/routine.webp"
            alt="The Routine tab in Recrown, with today’s treatments and a calendar of past days"
            width={820}
            height={1660}
            sizes="320px"
            loading="eager"
          />
        </div>
      }
      note="The routine calendar in Recrown, with example data."
      sources={["label", "male", "diagnosis", "shedding"]}
    >
      <Row title="Start smaller than you want to">
        <p>
          A routine you follow on a bad day beats a long one you drop in week three. Write down only what you already use or
          what your doctor has suggested, and attach it to something you do anyway, such as brushing your teeth.
        </p>
        <Table
          caption="An example week"
          heads={["What", "When", "Tied to"]}
          rows={[
            ["A daily treatment, as its label says", "Every morning and evening", "Brushing your teeth"],
            ["Medicated shampoo", "The days your doctor or the bottle says", "Your shower"],
            ["Progress photos", "Once a month, on the same date", "A calendar reminder"],
          ]}
        />
        <p>
          The <Link href="/tools/hair-routine-planner">hair routine planner</Link> makes a chart like this for your own week,
          ready to print.
        </p>
      </Row>

      <Row title="Why the ticks matter">
        <p>
          The label of a common minoxidil foam says to apply it twice a day, every day, and that using more won’t improve
          results. So the useful question at month four isn’t “how much did I use?” but “how often did I skip it?” A row of
          ticks answers that. Your memory won’t.
        </p>
        <p>Missed a day? Leave the box empty and go on tomorrow. An honest gap is worth more than a perfect chart.</p>
      </Row>

      <Row title="What goes in a hair journal">
        <p>One line is enough, and only on days when something happened:</p>
        <ul>
          <li>Started, stopped or changed a treatment.</li>
          <li>A haircut, color, bleach or chemical treatment.</li>
          <li>More shedding than is usual for you, or a scalp that itches or hurts.</li>
          <li>A fever, an operation, a stressful month, a new medicine.</li>
        </ul>
        <p>
          The last one matters more than it seems. Shedding often appears a few months after its cause, and by then few
          people make the link.
        </p>
      </Row>

      <Row title="Add a hair calendar">
        <p>
          Put your photo days in the same calendar as the rest of your life. Once a month is a good pace for most people. Our{" "}
          <Link href="/tools/hair-calendar">hair calendar</Link> creates a year of photo days that you can add to the
          calendar on your phone.
        </p>
      </Row>

      <Row title="Bring it to your appointment">
        <p>
          A dermatologist will want to know how long you’ve been losing hair and whether it came on quickly. A journal with
          dates and photos answers both in a minute, and it lists what you’ve tried and for how long.
        </p>
      </Row>

      <Row title="On paper or in an app">
        <p>
          Paper is fine. An app helps when you want photos, ticks and dates in one place. In Recrown the first scan is free,
          and the routine log is part of the paid subscription.
        </p>
      </Row>
    </Guide>
  );
}
