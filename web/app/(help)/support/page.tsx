import Link from "next/link";
import { ContactEmail } from "@/components/ContactEmail";
import { helpMetadata } from "@/lib/help";
import { site } from "@/lib/site";
import s from "../help.module.css";

export const metadata = helpMetadata(
  "/support",
  "Support",
  "Help with scans, 3D models, subscriptions and your data in Recrown, and how to reach us.",
);

export default function Support() {
  return (
    <>
      <div className={s.top}>
        <h1>Support</h1>
        <p className="lede">
          The usual problems and their fixes are below. If yours isn’t there, write to us. It helps to know your iPhone
          model, your iOS version and what you see on the screen.
        </p>
        <p className={s.mail}>
          <ContactEmail subject="Help with Recrown" />
        </p>
      </div>

      <div className={s.body}>
        <section className={s.row} id="scans">
          <h2>Scans</h2>
          <div className={s.text}>
            <section>
              <h3>The camera doesn’t open</h3>
              <p>
                On the scan screen, tap Open Settings and turn on Camera for Recrown. You can also tap Library and choose
                photos you already have.
              </p>
            </section>
            <section>
              <h3>I can’t start a new scan</h3>
              <p>
                The next scan opens on the day it’s due: 2 weeks, a month or 3 months after the last one. You can change
                that schedule in Profile. Every scan after the first needs Recrown Plus.
              </p>
            </section>
            <section>
              <h3>I didn’t get a reminder</h3>
              <p>
                In Profile, check that Scan reminders is on. Then check that your iPhone’s settings allow notifications
                from Recrown. The reminder comes at 10 in the morning on the day a scan is due.
              </p>
            </section>
          </div>
        </section>

        <section className={s.row} id="model">
          <h2>3D model</h2>
          <div className={s.text}>
            <section>
              <h3>My model is taking a long time</h3>
              <p>
                It usually takes a few minutes. Stay online and keep the app open. If you closed it, open it again and it
                picks up where it left off. If the app says the model couldn’t be built, tap Try again.
              </p>
            </section>
            <section>
              <h3>The model doesn’t look quite like me</h3>
              <p>
                AI draws the portraits it’s built from, so details can differ, including your hair. Compare your photos to
                see what has changed, not the model.
              </p>
            </section>
          </div>
        </section>

        <section className={s.row} id="subscription">
          <h2>Subscription</h2>
          <div className={s.text}>
            <section>
              <h3>I’ve paid, but Recrown Plus is locked</h3>
              <p>
                Tap Restore purchases, on the subscription screen or in Profile. Your iPhone has to be signed in to the
                Apple Account you paid with.
              </p>
            </section>
            <section>
              <h3>How do I cancel?</h3>
              <p>
                Open Settings on your iPhone, tap your name, then Subscriptions. Cancel at least 24 hours before the
                renewal date or the end of the free trial. Deleting the app doesn’t cancel it.
              </p>
            </section>
            <section>
              <h3>Can I get a refund?</h3>
              <p>
                Apple takes the payment and decides on refunds. Ask at{" "}
                <a href="https://reportaproblem.apple.com">reportaproblem.apple.com</a>.
              </p>
            </section>
          </div>
        </section>

        <section className={s.row} id="data">
          <h2>Your data</h2>
          <div className={s.text}>
            <section>
              <h3>How do I delete my scans?</h3>
              <p>
                In Profile, tap “Delete all my data”. To remove a single later scan, open it and tap “Delete this scan”.
                If you don’t have Recrown Plus, delete the app, which removes everything it stored on your iPhone.
              </p>
            </section>
            <section>
              <h3>I have a new iPhone</h3>
              <p>
                Recrown has no account, so your scans move with your iPhone’s own data: transfer it directly from the old
                phone, or restore a backup. If Recrown Plus is locked afterwards, tap Restore purchases.
              </p>
            </section>
            <section>
              <h3>Where do my photos go?</h3>
              <p>
                To OpenAI and Tripo, to build your 3D model. The <Link href="/privacy">privacy page</Link> has the
                details.
              </p>
            </section>
          </div>
        </section>

        <section className={s.row} id="health">
          <h2>Questions about hair loss</h2>
          <div className={s.text}>
            <p>
              We can help with the app, but not with a diagnosis or a treatment. Talk to a doctor about those. Your dated
              photos can be a useful thing to bring along.
            </p>
            {site.contact.owner && <p>Recrown is run by {site.contact.owner}.</p>}
          </div>
        </section>
      </div>
    </>
  );
}
