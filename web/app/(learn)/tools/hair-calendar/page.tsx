import Link from "next/link";
import { Row, Tool } from "@/components/learn/parts";
import { CalendarTool } from "@/components/tools/CalendarTool";
import { learnMetadata } from "@/lib/learn";

const slug = "hair-calendar";
export const metadata = learnMetadata("tools", slug);

export default function Page() {
  return (
    <Tool
      slug={slug}
      lede="The hardest part of tracking your hair is remembering to. Pick a day and a pace, and add a whole year of photo days to the calendar you already use."
      tool={<CalendarTool />}
    >
      <Row title="Which pace to pick">
        <ul>
          <li>Every 2 weeks, if you’re shedding a lot or in the first months of a new treatment.</li>
          <li>Every month, if you’re not sure. It suits most people.</li>
          <li>Every 3 months, if your hair changes slowly and you only want to keep an eye on it.</li>
        </ul>
        <p>
          More often than that rarely helps. Hair grows about half an inch in a month, so photos from the same week mostly
          show the light in your bathroom.
        </p>
      </Row>
      <Row title="What to do on a photo day">
        <p>
          Five photos, a couple of minutes: front, left, right, top and back. Same spot, same light, dry hair. The guide to{" "}
          <Link href="/guides/hair-progress-photos">hair progress photos</Link> has the details, and you can note anything
          that changed in a <Link href="/guides/hair-routine-journal">hair journal</Link>.
        </p>
      </Row>
      <Row title="About the file">
        <p>
          The .ics format works with Apple Calendar, Google Calendar and Outlook. The days are added as all-day events. Set
          your own alert if you want one, and delete the events whenever you like. The file is made in your browser.
        </p>
      </Row>
    </Tool>
  );
}
