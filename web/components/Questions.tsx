import { site } from "@/lib/site";
import s from "./Questions.module.css";

const questions = [
  {
    ask: "Do I have to pay to see my scan?",
    answer:
      "Not for the first one. Its five photos are free to look at. New scans, comparisons and the routine log need Recrown Plus, a paid subscription.",
  },
  {
    ask: "Do I need an account, or friends to invite?",
    answer: "Neither. There’s no sign-up, and nothing in the app unlocks by inviting people.",
  },
  {
    ask: "Is it a hair loss tracker or a hair growth tracker?",
    answer:
      "It works as both, because it shows change in either direction. Use it to watch your hairline or a thinning crown, to keep a “before” when you start minoxidil, or to follow a hair transplant in photos. It doesn’t make hair grow, and it doesn’t predict whether yours will.",
  },
  {
    ask: "Does Recrown measure my hair density?",
    answer:
      "No. It keeps a photo record and shows you two scans side by side. You do the looking. It doesn’t score, count or measure your hair.",
  },
  {
    ask: "Is it a medical app?",
    answer:
      "No. Recrown doesn’t diagnose or treat any condition. Talk to a doctor about hair loss, and before you start, change or stop a treatment. Dated photos can be a useful thing to bring along.",
  },
  {
    ask: "How do I photograph the top and back of my own head?",
    answer:
      "Hold the phone above or behind your head. The timer is already on for those two views, and Recrown checks the light and focus of each photo. If one is worth retaking, it tells you why, and you can still use it as it is. You can also choose photos you already have.",
  },
  {
    ask: "Can I scan as often as I like?",
    answer:
      "No. Hair changes slowly, so the next scan opens 2 weeks, a month or 3 months after the last one. You choose which.",
  },
  {
    ask: "Do my photos leave my iPhone?",
    answer:
      "Four of them do, once. When you finish your first scan, they go to OpenAI, which draws your AI portrait. The app tells you before you start. Later scans aren’t sent: they’re stored in the app, and the light and focus check runs on the iPhone itself. If you back up your iPhone, the backup includes them.",
  },
  {
    ask: "Can I delete my scans?",
    answer:
      "Yes. With Recrown Plus you can delete a later scan on its own, or all your data at once in Profile. Without it, delete the app: that removes everything it stored on your iPhone.",
  },
  {
    ask: "Which iPhones does it run on?",
    answer: `Any iPhone with iOS ${site.minimumIOS} or later. There’s no Android version.`,
  },
];

export function Questions() {
  return (
    <section className={`band ${s.questions}`} id="questions" aria-labelledby="questions-title">
      <h2 id="questions-title">Fair questions.</h2>
      <div>
        {questions.map((item) => (
          <details key={item.ask} name="questions">
            <summary>
              {item.ask}
              <svg width="20" height="20" viewBox="0 0 20 20" fill="none" stroke="currentColor" strokeWidth="2.2" strokeLinecap="round" aria-hidden="true">
                <path d="M10 3v14M3 10h14" />
              </svg>
            </summary>
            <p>{item.answer}</p>
          </details>
        ))}
      </div>
    </section>
  );
}
