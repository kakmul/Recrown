import Link from "next/link";
import { Row, Tool } from "@/components/learn/parts";
import { TimelineTool, type Plan } from "@/components/tools/TimelineTool";
import { learnMetadata } from "@/lib/learn";

const slug = "minoxidil-timeline-calculator";
export const metadata = learnMetadata("tools", slug);

const plans: Plan[] = [
  {
    id: "men",
    label: "Minoxidil 5% foam, men",
    steps: [
      {
        from: { days: 0 },
        to: { days: 14 },
        title: "Shedding may rise",
        text: "The label says hair loss may increase for up to two weeks. If it lasts longer, see your doctor.",
      },
      { from: { months: 2 }, title: "Earliest results", text: "The first point at which the label says results may show." },
      {
        from: { months: 4 },
        title: "Time to check in",
        text: "Some men need at least four months. If you see nothing by now, the label says to stop and ask your doctor.",
      },
      {
        from: { months: 6 },
        to: { months: 12 },
        title: "The fuller picture",
        text: "Dermatologists say results can take up to 6 to 12 months. Compare with your very first photos.",
      },
    ],
  },
  {
    id: "women",
    label: "Minoxidil, women",
    steps: [
      {
        from: { days: 0 },
        to: { days: 56 },
        title: "Shedding may rise",
        text: "A temporary increase can last for the first two to eight weeks. It’s expected, and hard to watch.",
      },
      { from: { months: 3 }, title: "Photos, no verdict", text: "A good day for a set of photos. It’s too early to judge by them." },
      {
        from: { months: 6 },
        to: { months: 12 },
        title: "Time to judge",
        text: "Dermatologists say it takes about 6 to 12 months of continuous use to know how well it works for you.",
      },
    ],
  },
  {
    id: "finasteride",
    label: "Finasteride, men",
    steps: [
      { from: { days: 0 }, title: "First pill, first photos", text: "Take a full set today. This is the “before” you’ll compare with." },
      { from: { months: 3 }, title: "Photos, no verdict", text: "Take another set. Results aren’t expected yet." },
      { from: { months: 6 }, title: "First results may show", text: "Dermatologists say that if it helps, you start to see it in about six months." },
      { from: { months: 12 }, title: "One year", text: "Compare with day one, and talk through the result with the doctor who prescribes it." },
    ],
  },
];

export default function Page() {
  return (
    <Tool
      slug={slug}
      lede="“Give it a few months” is easier with a date on it. Enter the day you started, or plan to start, and see when shedding may settle and when results may show."
      tool={<TimelineTool plans={plans} choose="What are you using?" dateLabel="Start date" file="minoxidil-timeline.ics" />}
      sources={["label", "male", "female"]}
    >
      <Row title="How to read your dates">
        <p>
          The dates are the usual moments described by a drug label and by the American Academy of Dermatology, counted from
          your start date. They don’t predict whether the treatment will work for you. For some people it doesn’t.
        </p>
        <p>
          The details behind each step, including what happens when you stop, are in{" "}
          <Link href="/guides/minoxidil-results-timeline">minoxidil results, month by month</Link>.
        </p>
      </Row>
      <Row title="Make the dates count">
        <ul>
          <li>Take photos on day one, before the first dose, and again at every step.</li>
          <li>
            Keep track of the days you use it. The <Link href="/tools/hair-routine-planner">hair routine planner</Link>{" "}
            prints a chart for that.
          </li>
          <li>Follow the leaflet of your own product. Strengths and instructions differ.</li>
        </ul>
      </Row>
      <Row title="Don’t wait for a date">
        <p>
          Stop and ask a doctor straight away if you get chest pain, a rapid heartbeat, faintness or dizziness on minoxidil.
          Women shouldn’t use the men’s 5% foam. If you’re pregnant, might be, or are breastfeeding, talk to a doctor before
          you use either one.
        </p>
      </Row>
    </Tool>
  );
}
