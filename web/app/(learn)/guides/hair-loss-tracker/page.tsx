import Link from "next/link";
import { Example, Guide, Row, Table } from "@/components/learn/parts";
import { learnMetadata } from "@/lib/learn";

const slug = "hair-loss-tracker";
export const metadata = learnMetadata("guides", slug);

export default function Page() {
  return (
    <Guide
      slug={slug}
      lede="Hair loss is easy to miss while it happens. Dermatologists say people can have it for months or years before they notice. Dated photos, taken the same way each time, are the simplest hair loss tracker there is."
      picture={
        <>
          <Example opening view="front" alt="Example head from the front, first photo" />
          <Example opening scan="latest" view="front" alt="The same example head three months later, thinner at the front" />
        </>
      }
      note="Example images: the same head, three months apart."
      sources={["signs", "shedding", "medline", "growth"]}
    >
      <Row title="What to watch">
        <p>
          Hair loss rarely starts everywhere at once. The American Academy of Dermatology describes these gradual signs,
          and each one can be photographed:
        </p>
        <ul>
          <li>A hairline that moves back a little more each year.</li>
          <li>A bald spot on the head that slowly grows.</li>
          <li>A part that gets wider. In women this is often the first sign.</li>
          <li>A ponytail that feels thinner than it used to.</li>
        </ul>
        <p>
          Take all five views every time: front, left, right, top and back. The place you worry about today may not be the
          place that changes.
        </p>
      </Row>

      <Row title="How often to take photos">
        <p>
          Once a month suits most people. Scalp hair grows somewhere around half an inch in that time, so photos taken
          every day mostly show you light, sleep and haircuts.
        </p>
        <Table
          caption="Choosing a pace"
          heads={["Pace", "Good for", "Watch out for"]}
          rows={[
            ["Every 2 weeks", "Heavy shedding, or the first months of a new treatment", "Small differences that are only light"],
            ["Every month", "Most people", "Haircuts between two photos"],
            ["Every 3 months", "Slow, long-term watching", "Forgetting. Put it in a calendar"],
          ]}
        />
        <p>
          The <Link href="/tools/hair-calendar">hair calendar</Link> turns your pace into dates you can add to your phone.
        </p>
      </Row>

      <Row title="What to write next to them">
        <p>
          A photo shows what changed. Your notes help explain why. Shedding often shows up a few months after its cause, so
          the reason is easy to forget by the time you see it. With each set, note:
        </p>
        <ul>
          <li>Your last haircut, and whether your hair was dry and unstyled.</li>
          <li>Any treatment you started, stopped or often skipped.</li>
          <li>Illness with a high fever, surgery, childbirth, a lot of stress or a large weight loss.</li>
          <li>New medicines, including birth control you started or stopped.</li>
        </ul>
      </Row>

      <Row title="Don’t count hairs">
        <p>
          Counting what lands in the shower sounds exact, but “normal” is a wide range. The American Academy of
          Dermatology says 50 to 100 hairs a day. MedlinePlus says roughly 50 to 200. A clear increase over what’s usual
          for you is worth writing down. A number on its own isn’t.
        </p>
      </Row>

      <Row title="How to read your record">
        <ul>
          <li>Compare today with your first set, not with last week.</li>
          <li>Compare the same angle in the same light. If the light differs, leave that pair out.</li>
          <li>Wait until you see the same change in two or three sets in a row before you believe it.</li>
        </ul>
        <p>
          You can line up two photos in the <Link href="/tools/before-and-after-hair-photos">before and after tool</Link>.
          Nothing is uploaded.
        </p>
      </Row>

      <Row title="When photos aren’t enough">
        <p>
          A tracker shows change. It can’t tell you the cause. If hair comes out suddenly, in patches or in clumps, or your
          scalp hurts, itches or scales, see a doctor instead of waiting for the next photo day. The guide on{" "}
          <Link href="/guides/alopecia-when-to-see-a-doctor">when to see a doctor</Link> lists the signs.
        </p>
      </Row>
    </Guide>
  );
}
