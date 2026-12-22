import type { Metadata } from "next";
import { site } from "./site";

/** The guides and the free tools: their addresses, search titles and what links to what. */
export type Kind = "guides" | "tools";

export type LearnPage = {
  slug: string;
  /** The search result's title, about 60 characters at most. */
  title: string;
  /** The search result's text, about 155 characters at most. */
  description: string;
  /** The page's own heading, also used wherever the page is linked. */
  name: string;
  /** One line for the list pages. */
  card: string;
  guides: string[];
  tools: string[];
};

/** Change this when the facts on the guides have been checked against their sources again. */
export const factsChecked = { iso: "2026-12-22", text: "December 22, 2026" };

export const guides: LearnPage[] = [
  {
    slug: "hair-loss-tracker",
    title: "Hair Loss Tracker Guide: How to Track Hair Loss at Home",
    description:
      "What to photograph, how often, and what to write down so you can tell whether you’re losing hair. A simple hair loss tracker method, with sources.",
    name: "How to track hair loss",
    card: "What to photograph, how often, and what to write next to it.",
    guides: ["receding-hairline", "thinning-hair-crown", "hair-progress-photos"],
    tools: ["before-and-after-hair-photos", "hair-calendar"],
  },
  {
    slug: "hair-growth-tracker",
    title: "Hair Growth Tracker Guide: Track Length and Regrowth",
    description:
      "Length and coverage need different methods. How to measure hair growth, how to follow regrowth in photos, and how many months to give it.",
    name: "How to track hair growth",
    card: "Length with a tape, coverage with photos, and how long to wait.",
    guides: ["minoxidil-results-timeline", "hair-progress-photos", "hair-routine-journal"],
    tools: ["hair-growth-calculator", "before-and-after-hair-photos"],
  },
  {
    slug: "hair-progress-photos",
    title: "Hair Progress Photos: How to Take Before and After Shots",
    description:
      "The five angles, the light, the hair and the spot. How to take hair progress photos on your own that still compare fairly months later.",
    name: "How to take hair progress photos",
    card: "Five angles and the few things to keep the same every time.",
    guides: ["hair-loss-tracker", "receding-hairline", "thinning-hair-crown"],
    tools: ["hair-photo-check", "before-and-after-hair-photos"],
  },
  {
    slug: "receding-hairline",
    title: "Receding Hairline: Signs to Look For and How to Track It",
    description:
      "What a receding hairline looks like, how to photograph yours so months compare, and what the minoxidil label says about hairlines.",
    name: "Is my hairline receding?",
    card: "What recession looks like, and how to check yours over months.",
    guides: ["thinning-hair-crown", "hair-progress-photos", "alopecia-when-to-see-a-doctor"],
    tools: ["before-and-after-hair-photos", "hair-photo-check"],
  },
  {
    slug: "thinning-hair-crown",
    title: "Thinning Hair or Balding Crown? How to Check and Track It",
    description:
      "How to tell shedding from thinning, how to photograph your own crown and part, and when a change on your scalp needs a doctor.",
    name: "Thinning hair at the crown or part",
    card: "Shedding or thinning? How to see the top of your own head.",
    guides: ["receding-hairline", "alopecia-when-to-see-a-doctor", "hair-loss-tracker"],
    tools: ["before-and-after-hair-photos", "hair-calendar"],
  },
  {
    slug: "minoxidil-results-timeline",
    title: "Minoxidil Results Timeline: What to Expect Month by Month",
    description:
      "When minoxidil and finasteride results can show, why shedding may rise at first and what happens if you stop, from the label and dermatologists.",
    name: "Minoxidil results, month by month",
    card: "First weeks, first results, and when to ask a doctor.",
    guides: ["hair-routine-journal", "hair-growth-tracker", "thinning-hair-crown"],
    tools: ["minoxidil-timeline-calculator", "hair-routine-planner"],
  },
  {
    slug: "hair-transplant-timeline",
    title: "Hair Transplant Timeline: From Week 1 to Month 12",
    description:
      "When transplanted hair falls out, when growth shows and when to judge the result, plus how to keep a photo record before and after surgery.",
    name: "Hair transplant timeline",
    card: "The shed, the wait and the result, with photo days to plan.",
    guides: ["hair-progress-photos", "hair-growth-tracker", "receding-hairline"],
    tools: ["hair-transplant-timeline-calculator", "before-and-after-hair-photos"],
  },
  {
    slug: "hair-routine-journal",
    title: "Hair Routine and Hair Journal: How to Keep One That Lasts",
    description:
      "What belongs in a hair journal, how to set up a hair routine you can keep, and how a hair calendar makes your progress photos easier to read.",
    name: "How to keep a hair routine and journal",
    card: "A routine you can keep, and one line a day to remember it.",
    guides: ["minoxidil-results-timeline", "hair-growth-tracker", "hair-loss-tracker"],
    tools: ["hair-routine-planner", "hair-calendar"],
  },
  {
    slug: "hair-scanner",
    title: "Hair Scanner Apps: What a Hair Scan Can and Can’t Show",
    description:
      "What a phone hair scan, an AI hair analysis and a 3D scan can really tell you, and seven questions to ask before you pay for a hair scanner app.",
    name: "What a hair scanner app can and can’t tell you",
    card: "Scores, AI and 3D scans, and what to ask before you pay.",
    guides: ["hair-loss-tracker", "alopecia-when-to-see-a-doctor", "hair-progress-photos"],
    tools: ["hair-photo-check", "before-and-after-hair-photos"],
  },
  {
    slug: "alopecia-when-to-see-a-doctor",
    title: "Alopecia: What It Means and When to See a Doctor",
    description:
      "Alopecia is the medical word for hair loss. The common kinds, the signs worth getting checked, and what to bring to the appointment.",
    name: "Alopecia, and when to see a doctor",
    card: "The common kinds of hair loss, and the signs to get checked.",
    guides: ["thinning-hair-crown", "receding-hairline", "hair-loss-tracker"],
    tools: ["before-and-after-hair-photos", "hair-calendar"],
  },
];

export const tools: LearnPage[] = [
  {
    slug: "before-and-after-hair-photos",
    title: "Before and After Hair Photos: Free Side by Side Maker",
    description:
      "Line up two hair photos, slide between them and save them side by side. Free, no sign-up, and your photos never leave your browser.",
    name: "Before and after hair photos",
    card: "Line up two photos, slide between them, save them side by side.",
    guides: ["hair-progress-photos", "hair-loss-tracker", "receding-hairline"],
    tools: ["hair-photo-check", "hair-calendar"],
  },
  {
    slug: "hair-photo-check",
    title: "Free Hair Photo Check: Light, Focus and Size",
    description:
      "Check whether a hair photo is bright, sharp and large enough to compare later. Free, no sign-up, and the photo stays in your browser.",
    name: "Hair photo check",
    card: "Is this photo bright and sharp enough to compare later?",
    guides: ["hair-progress-photos", "hair-scanner", "thinning-hair-crown"],
    tools: ["before-and-after-hair-photos", "hair-calendar"],
  },
  {
    slug: "hair-calendar",
    title: "Hair Calendar: Free Progress Photo Schedule",
    description:
      "Pick a start date and a pace, and get a year of hair photo days to add to your own calendar. Free, with no sign-up.",
    name: "Hair calendar",
    card: "A year of photo days, ready for your own calendar.",
    guides: ["hair-loss-tracker", "hair-routine-journal", "hair-progress-photos"],
    tools: ["hair-routine-planner", "before-and-after-hair-photos"],
  },
  {
    slug: "hair-growth-calculator",
    title: "Hair Growth Calculator: How Long Will It Take?",
    description:
      "How long to grow your hair from one length to another, as a range from slow to fast growth. Free, in inches or centimeters.",
    name: "Hair growth calculator",
    card: "How long from this length to that one, slow to fast.",
    guides: ["hair-growth-tracker", "hair-routine-journal", "hair-progress-photos"],
    tools: ["hair-calendar", "before-and-after-hair-photos"],
  },
  {
    slug: "minoxidil-timeline-calculator",
    title: "Minoxidil Timeline Calculator: Your Dates, Month by Month",
    description:
      "Enter the day you started minoxidil or finasteride and see the dates when shedding may settle and results may show. Free, with sources.",
    name: "Minoxidil timeline calculator",
    card: "Your start date, turned into the dates worth knowing.",
    guides: ["minoxidil-results-timeline", "hair-growth-tracker", "hair-routine-journal"],
    tools: ["hair-routine-planner", "hair-calendar"],
  },
  {
    slug: "hair-transplant-timeline-calculator",
    title: "Hair Transplant Timeline Calculator: Growth by Date",
    description:
      "Enter your hair transplant date and see when shedding, early growth and the full result usually come, plus photo days. Free, with sources.",
    name: "Hair transplant timeline calculator",
    card: "Your surgery date, turned into shed, growth and result dates.",
    guides: ["hair-transplant-timeline", "hair-progress-photos", "hair-growth-tracker"],
    tools: ["before-and-after-hair-photos", "hair-calendar"],
  },
  {
    slug: "hair-routine-planner",
    title: "Hair Routine Planner: Free Weekly Chart to Print",
    description:
      "Choose what you use and on which days, then print a weekly hair routine chart to tick off. Free, with no sign-up.",
    name: "Hair routine planner",
    card: "A weekly chart to print and tick off.",
    guides: ["hair-routine-journal", "minoxidil-results-timeline", "hair-growth-tracker"],
    tools: ["hair-calendar", "minoxidil-timeline-calculator"],
  },
];

const shelves = { guides, tools };

export function learnPage(kind: Kind, slug: string): LearnPage {
  const page = shelves[kind].find((item) => item.slug === slug);
  if (!page) throw new Error(`No page called ${kind}/${slug} in lib/learn.ts`);
  return page;
}

export function learnPath(kind: Kind, slug?: string) {
  return slug ? `/${kind}/${slug}` : `/${kind}`;
}

/** The head of a guide, a tool or one of the two list pages. */
export function pageMetadata(path: string, title: string, description: string, type: "article" | "website" = "website"): Metadata {
  return {
    title,
    description,
    alternates: { canonical: path },
    openGraph: {
      type,
      siteName: site.name,
      title,
      description,
      url: path,
      // Setting openGraph here drops the picture app/opengraph-image.jpg gives the home page.
      images: { url: "/opengraph-image.jpg", width: 1200, height: 630 },
    },
  };
}

export function learnMetadata(kind: Kind, slug: string): Metadata {
  const page = learnPage(kind, slug);
  return pageMetadata(learnPath(kind, slug), page.title, page.description, kind === "guides" ? "article" : "website");
}
