import Link from "next/link";
import { Row, Tool } from "@/components/learn/parts";
import { TimelineTool, type Plan } from "@/components/tools/TimelineTool";
import { learnMetadata } from "@/lib/learn";

const slug = "hair-transplant-timeline-calculator";
export const metadata = learnMetadata("tools", slug);

const plans: Plan[] = [
  {
    id: "transplant",
    label: "Hair transplant",
    steps: [
      { from: { days: 0 }, title: "Surgery day", text: "Have a full set of photos ready from the days before: front, sides, top and back." },
      { from: { days: 10 }, title: "Stitches come out", text: "If you have them, and if your surgeon agrees. Exercise usually waits until about three weeks." },
      {
        from: { days: 14 },
        to: { days: 56 },
        title: "The transplanted hair falls out",
        text: "It’s normal between two and eight weeks after surgery. It’s expected to grow back.",
      },
      { from: { months: 3 }, title: "The low point", text: "Your hair may look thinner than before the surgery. Take photos, but don’t judge by them." },
      { from: { months: 6 }, to: { months: 9 }, title: "Results for most people", text: "Most patients see results in this period. Compare with the photos from before." },
      { from: { months: 12 }, title: "The full result", text: "Some people need a full year. A good day for a last set and a talk with your surgeon." },
    ],
  },
];

export default function Page() {
  return (
    <Tool
      slug={slug}
      lede="New hair falls out before it grows, and month three can look worse than day one. Enter your surgery date to see when each stage usually comes."
      tool={<TimelineTool plans={plans} choose="" dateLabel="Date of your surgery" file="hair-transplant-timeline.ics" />}
      sources={["transplant", "cleveland"]}
    >
      <Row title="How to read your dates">
        <p>
          The stages come from the American Academy of Dermatology and Cleveland Clinic, counted from your surgery date. Your
          healing depends on what was done and on you. Where your surgeon says something different, follow your surgeon.
        </p>
      </Row>
      <Row title="Photo days">
        <p>
          Take one set in the week before surgery. After that, wait until your surgeon says the scalp has healed, then use
          months 3, 6, 9 and 12. Adding the timeline to your calendar puts most of these days in it. The{" "}
          <Link href="/guides/hair-transplant-timeline">hair transplant timeline guide</Link> explains each stage.
        </p>
      </Row>
      <Row title="Call the clinic, not the calendar">
        <p>
          Growing pain, swelling, redness, bleeding, pus or a fever are reasons to call your surgeon on the same day,
          whatever a timeline says.
        </p>
      </Row>
    </Tool>
  );
}
