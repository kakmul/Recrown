import Link from "next/link";
import { Row, Tool } from "@/components/learn/parts";
import { RoutineTool } from "@/components/tools/RoutineTool";
import { learnMetadata } from "@/lib/learn";

const slug = "hair-routine-planner";
export const metadata = learnMetadata("tools", slug);

export default function Page() {
  return (
    <Tool
      slug={slug}
      lede="Pick what you use, choose the days and print a chart for the bathroom wall. A box you can tick is harder to forget than a plan in your head."
      tool={<RoutineTool />}
    >
      <Row title="How to use the chart">
        <ul>
          <li>Print one page for each week, or put it in a plastic sleeve and use a wipeable pen.</li>
          <li>Hang it where you do the routine, not where you plan it.</li>
          <li>Missed a day? Leave the box empty and carry on. Don’t use double the next day.</li>
          <li>Keep the filled pages. After a few months they show how often you really did it.</li>
        </ul>
      </Row>
      <Row title="Keep it short">
        <p>
          Start with what you already use. Three lines you follow beat nine you give up on. If you’re not sure whether
          something belongs in your routine, ask a doctor or pharmacist before you add it.
        </p>
      </Row>
      <Row title="Next to the chart">
        <p>
          A chart shows what you did. It doesn’t show what changed. Add a set of photos once a month, and one line whenever
          something is different. <Link href="/guides/hair-routine-journal">How to keep a hair routine and journal</Link>{" "}
          covers both.
        </p>
      </Row>
    </Tool>
  );
}
