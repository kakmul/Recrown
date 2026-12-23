import Link from "next/link";
import { Example, Guide, Row, Table } from "@/components/learn/parts";
import { learnMetadata } from "@/lib/learn";

const slug = "hair-scanner";
export const metadata = learnMetadata("guides", slug);

export default function Page() {
  return (
    <Guide
      slug={slug}
      lede="A hair scan on your phone is a set of photos with software on top. That can be useful. It isn’t an examination, and a score out of 100 isn’t a diagnosis. Here is what to expect from one."
      picture={
        <>
          <Example opening view="left" alt="Example scan photo of the left side of a head" />
          <Example opening view="right" alt="Example scan photo of the right side of a head" />
        </>
      }
      note="Example images: two of the five photos in a Recrown scan."
      sources={["diagnosis", "medline"]}
    >
      <Row title="Three kinds of hair scan">
        <Table
          caption="What each one gives you"
          heads={["Kind", "What you get", "What to keep in mind"]}
          rows={[
            ["AI hair analysis", "A score or a written verdict from one or more photos", "Light, angle and wet hair can move a score. Ask what the number is based on"],
            ["Photo record", "Dated photos you compare yourself", "Only as good as your light and your angles"],
            ["3D hair scan", "A model of your head that you can turn", "It shows shape and coverage. It doesn’t count hairs"],
          ]}
        />
      </Row>

      <Row title="What a phone can show">
        <ul>
          <li>Where your hairline, part and crown are today.</li>
          <li>Whether they look different from a few months ago, if the photos match.</li>
          <li>Places you can’t see in a mirror.</li>
        </ul>
      </Row>

      <Row title="What it can’t">
        <p>
          It can’t find the cause. A dermatologist asks how long it has been going on and whether it came on quickly, looks
          closely at your scalp, gently pulls on your hair and may order a blood test or take a small sample of skin. No
          camera app does that. Be careful with any app that names a disease, or that tells you a treatment will work.
        </p>
      </Row>

      <Row title="Seven questions before you pay">
        <ul>
          <li>Can you see the price before you take the photos?</li>
          <li>Do you see your result, or is it locked behind a payment after the scan?</li>
          <li>Does it say what a score means and how it was made?</li>
          <li>Where do your photos go, and which companies receive them?</li>
          <li>Can you delete them, and how?</li>
          <li>Do you need an account, or friends to invite?</li>
          <li>Is a trial ended in your phone’s own subscription settings?</li>
        </ul>
      </Row>

      <Row title="What people complain about">
        <p>
          In December 2026 we read 216 one-star and two-star reviews of hair apps on the U.S. App Store and gave each one a
          main complaint. Price came first with 59 reviews. Results that were locked until you paid came second with 50.
          Crashes, errors and login trouble were third with 33.
        </p>
        <p className="note">
          Apple shows only some of the written reviews, and about half of these were about one app, so read this as a list
          of common complaints and not as a survey.
        </p>
      </Row>

      <Row title="How Recrown does it">
        <p>
          We make Recrown, so here are our own answers. It’s a photo record: five guided photos, dated and kept together.
          It gives you no score, builds no 3D model and doesn’t measure density. You compare the photos yourself. The first
          scan is free to see, and later scans, comparisons and the routine log need a paid subscription. There’s no
          account to make. Your photos are stored on your iPhone, with a copy in Recrown’s own cloud storage once you
          take a scan. The photos of your first scan also go to OpenAI, which draws AI portraits of you. It’s a picture,
          not a measurement.
        </p>
        <p>
          Prefer no app at all? The <Link href="/tools/hair-photo-check">hair photo check</Link> and the{" "}
          <Link href="/tools/before-and-after-hair-photos">before and after tool</Link> work in your browser and send your
          photos nowhere.
        </p>
      </Row>
    </Guide>
  );
}
