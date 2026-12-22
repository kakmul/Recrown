import Link from "next/link";
import { Row, Tool } from "@/components/learn/parts";
import { GrowthTool } from "@/components/tools/GrowthTool";
import { learnMetadata } from "@/lib/learn";

const slug = "hair-growth-calculator";
export const metadata = learnMetadata("tools", slug);

export default function Page() {
  return (
    <Tool
      slug={slug}
      lede="How long until your hair reaches the length you want? Nobody can give you one honest number, so this gives you three: for slow growth, fast growth and in between."
      tool={<GrowthTool />}
      sources={["growth", "label"]}
    >
      <Row title="How it works">
        <p>
          Medical News Today gives an average of 0.5 to 1.7 centimeters a month, or about 0.2 to 0.7 inches. Those are the
          slow and fast lines. The line in between uses half an inch a month. The calculator divides the length you still
          need by each speed, and takes off what you lose to trims.
        </p>
      </Row>
      <Row title="Find your own speed">
        <p>
          Measure one section of hair today, from scalp to tip, and again in a month without cutting it. The difference is
          your speed. <Link href="/guides/hair-growth-tracker">How to track hair growth</Link> explains where to measure.
        </p>
      </Row>
      <Row title="What it can’t tell you">
        <ul>
          <li>Whether hair will grow back where it has thinned. This is about the length of hair that’s growing now.</li>
          <li>How long your hair can get. Each hair falls out after some years, so everyone has a longest length.</li>
          <li>How much breaks off. If your hair seems stuck at one length, the ends may be breaking as fast as it grows.</li>
        </ul>
      </Row>
    </Tool>
  );
}
