import Link from "next/link";
import { Row, Tool } from "@/components/learn/parts";
import { BeforeAfterTool } from "@/components/tools/BeforeAfterTool";
import { learnMetadata } from "@/lib/learn";

const slug = "before-and-after-hair-photos";
export const metadata = learnMetadata("tools", slug);

export default function Page() {
  return (
    <Tool
      slug={slug}
      lede="Add two photos of your hair, line them up and slide between then and now. Save them side by side when they match. Free, with no sign-up."
      tool={<BeforeAfterTool />}
    >
      <Row title="How to use it">
        <ul>
          <li>Add an older photo under Before and a newer one under After. Use the same angle for both.</li>
          <li>Switch to See-through, then move and enlarge each photo until the eyebrows or ears sit on top of each other.</li>
          <li>Go back to Slide and drag the divider across your hairline, part or crown.</li>
          <li>Add the dates and save the pair as one picture.</li>
        </ul>
      </Row>
      <Row title="A fair comparison">
        <p>
          This tool can match size and position. It can’t match light, wet hair or a haircut, and any of those can look like
          hair loss or growth. If one photo is much brighter than the other, treat the pair with care. The guide to{" "}
          <Link href="/guides/hair-progress-photos">hair progress photos</Link> shows how to take pairs that match.
        </p>
      </Row>
      <Row title="Your photos">
        <p>
          They’re opened by your browser on your own device. We don’t receive them, and nothing is stored. The saved picture
          has no hidden data in it, such as where the photo was taken.
        </p>
      </Row>
    </Tool>
  );
}
