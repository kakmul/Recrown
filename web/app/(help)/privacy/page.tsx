import { ContactEmail } from "@/components/ContactEmail";
import { helpMetadata } from "@/lib/help";
import { site } from "@/lib/site";
import s from "../help.module.css";

export const metadata = helpMetadata(
  "/privacy",
  "Privacy",
  "What Recrown stores on your iPhone, what it doesn’t send anywhere, and how to delete it.",
);

const places = [
  {
    what: "The five photos of a scan",
    who: "Your iPhone only",
    kept: "Until you delete them.",
  },
  {
    what: "Your name, answers, plan and routine log",
    who: "Your iPhone only",
    kept: "Until you delete them.",
  },
  {
    what: "Your purchase",
    who: "Apple",
    kept: "As Apple’s own policy sets out.",
  },
];

/** Every statement here describes what the app does today. Check it again when the app changes. */
export default function Privacy() {
  return (
    <>
      <div className={s.top}>
        <h1>Privacy</h1>
        <p className="lede">
          Recrown keeps your scans on your iPhone and doesn’t upload them. This page says what is stored there, what Apple
          handles, and how to delete your data.
        </p>
        <p className="note">Last updated {site.privacyUpdated}</p>
      </div>

      <div className={s.body}>
        <table className={s.table}>
          <caption>What goes where</caption>
          <thead>
            <tr>
              <th scope="col">What</th>
              <th scope="col">Who has it</th>
              <th scope="col">How long it’s kept</th>
            </tr>
          </thead>
          <tbody>
            {places.map((place) => (
              <tr key={place.what}>
                <th scope="row">{place.what}</th>
                <td data-label="Who has it">{place.who}</td>
                <td data-label="How long">{place.kept}</td>
              </tr>
            ))}
          </tbody>
        </table>

        <section className={s.row} id="on-your-iphone">
          <h2>What stays on your iPhone</h2>
          <div className={s.text}>
            <p>Recrown has no account. These are stored in the app on your iPhone:</p>
            <ul>
              <li>your scan photos</li>
              <li>the name you enter</li>
              <li>
                your answers about yourself and your hair, such as your age range, gender, hair loss, family history,
                treatments and stress
              </li>
              <li>your scan schedule and your routine log</li>
            </ul>
            <p>
              If your iPhone has a passcode, the photos can’t be read while it’s locked. Scan reminders are set on the
              iPhone itself.
            </p>
            <p>
              If you back up your iPhone, the backup includes what Recrown has stored. That copy is kept by Apple, or on
              the computer you back up to.
            </p>
          </div>
        </section>

        <section className={s.row} id="sent">
          <h2>What Recrown sends</h2>
          <div className={s.text}>
            <p>
              The app doesn’t send your photos, your name, your answers, your plan or your routine log to us or to anyone
              else. No AI service is involved.
            </p>
            <p>
              The app checks the light and focus of each photo on the iPhone itself. Your face is in these pictures.
              Recrown doesn’t use them to recognize or identify you.
            </p>
            <p>The app does ask Apple about your subscription. That’s covered under Purchases and Apple.</p>
          </div>
        </section>

        <section className={s.row} id="deleting">
          <h2>Deleting your data</h2>
          <div className={s.text}>
            <ul>
              <li>
                <strong>Everything:</strong> in the app, go to Profile and tap “Delete all my data”.
              </li>
              <li>
                <strong>One scan:</strong> open it and tap “Delete this scan”. Your first scan is what the others are
                compared against, so it can only be deleted along with everything else.
              </li>
              <li>
                <strong>Without Recrown Plus:</strong> Profile opens with a subscription. If you don’t have one, delete
                the app. That removes everything it stored on your iPhone.
              </li>
            </ul>
            <p>
              This doesn’t reach older backups of your iPhone. You delete those with Apple, or on the computer that holds
              them.
            </p>
            <p>Deleting your data or the app doesn’t cancel a subscription. You do that in your Apple Account settings.</p>
          </div>
        </section>

        <section className={s.row} id="apple">
          <h2>Purchases and Apple</h2>
          <div className={s.text}>
            <p>
              Apple takes the payment for Recrown Plus. We don’t get your name or card details. The app asks Apple
              whether your subscription is active. Apple also gives us sales totals and, if you’ve chosen to share
              analytics with app developers, crash and usage reports.
            </p>
            <p>
              <a href="https://www.apple.com/legal/privacy/">Apple’s privacy policy</a>
            </p>
          </div>
        </section>

        <section className={s.row} id="tracking">
          <h2>Ads, analytics and this website</h2>
          <div className={s.text}>
            <p>
              The app has no ads and no analytics or tracking code. Neither does this website, and it sets no cookies.
              Vercel hosts the site and handles technical details such as your IP address to deliver its pages.
            </p>
            <p>
              If you write to us, we get your email address and whatever you send, and use them to answer you. Please
              leave scan photos out unless you want us to see them.
            </p>
          </div>
        </section>

        <section className={s.row} id="children">
          <h2>Children</h2>
          <div className={s.text}>
            <p>
              Recrown isn’t meant for children under 13. If a child has used it, deleting the app removes what it stored
              on the iPhone. Write to us if you need help with that.
            </p>
          </div>
        </section>

        <section className={s.row} id="contact">
          <h2>Your rights, changes and contact</h2>
          <div className={s.text}>
            <p>
              Depending on where you live, the law may let you ask for a copy of your data, or have it corrected or
              deleted. What the app stores is on your iPhone, where you can do that yourself. For an email you’ve sent us,
              or anything else, write to us.
            </p>
            <p>When the app changes what it does with your data, we’ll change this page and the date at the top.</p>
            <p>
              {site.contact.owner && `Recrown is run by ${site.contact.owner}. `}
              Write to <ContactEmail subject="Privacy question" />.
            </p>
          </div>
        </section>
      </div>
    </>
  );
}
