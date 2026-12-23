import { ContactEmail } from "@/components/ContactEmail";
import { helpMetadata } from "@/lib/help";
import { site } from "@/lib/site";
import s from "../help.module.css";

export const metadata = helpMetadata(
  "/privacy",
  "Privacy",
  "What Recrown stores on your iPhone and in its cloud storage, what goes to OpenAI to draw your AI portraits, and how to delete it.",
);

const places = [
  {
    what: "The photos of every scan, and the AI pictures drawn from your first one",
    who: "Your iPhone, and Recrown’s cloud storage at Cloudflare",
    kept: "Until you delete them.",
  },
  {
    what: "The five photos of your first scan",
    who: "Also OpenAI, which draws the AI pictures",
    kept: "At OpenAI, normally up to 30 days.",
  },
  {
    what: "Your name, answers, plan and routine log",
    who: "Your iPhone, and Recrown’s database at Supabase",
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
          Recrown keeps your scans on your iPhone. Once you take a scan, it also keeps a copy of your photos, your
          name, your answers and your routine log in its own cloud storage. The photos of your first scan are sent to
          OpenAI as well, which draws your AI portraits. This page says what is stored, where, and how to delete it.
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
          <h2>What’s stored on your iPhone</h2>
          <div className={s.text}>
            <p>These are stored in the app on your iPhone:</p>
            <ul>
              <li>your scan photos and your AI portraits</li>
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

        <section className={s.row} id="cloud">
          <h2>The copy in Recrown’s cloud storage</h2>
          <div className={s.text}>
            <p>
              The app says this right above the button that starts a scan, and tapping it means you agree. Once that
              scan is saved, it keeps a copy of everything in the list above in Recrown’s cloud storage, and keeps that
              copy up to date as you scan, change an answer or tick off your routine. Until then, nothing is stored
              there: if you leave the camera before the scan is done, nothing is sent. There’s no way to take a scan
              without the copy. If you don’t want it, tap “Not now” instead.
            </p>
            <p>The copy also holds a few details the app adds:</p>
            <ul>
              <li>when each scan was taken, and what the app measured in each photo: its size, light and focus</li>
              <li>
                your iPhone model, its iOS version, the version of Recrown, whether it’s a test version, and your time
                zone
              </li>
              <li>that you agreed to this, and when, and whether you agreed to the AI portraits</li>
              <li>
                when you began the setup, whether you’ve finished it, and whether you’ve seen the page that asks you to
                rate the app
              </li>
              <li>when each of these was first saved in the copy and when it last changed</li>
            </ul>
            <p>
              Recrown has no account to sign in to. The first time it stores something, the app makes a random
              identifier for your copy and keeps it in your iPhone’s keychain. It isn’t your name, your email or your
              Apple Account. Whether you’ve subscribed isn’t stored with it.
            </p>
            <p>
              The photos and AI portraits are kept at <strong>Cloudflare</strong>, in North America. Everything else is
              kept in a database at <strong>Supabase</strong>, in the United States, which also looks after the
              identifier. Both keep it on our behalf. It’s sent over an encrypted connection, and the storage isn’t
              public: the app on your iPhone can read and change only your own copy. We run the service, so we have
              access to it too.
            </p>
            <p>
              As with any internet connection, these services see your IP address when the app talks to them, and they
              keep technical logs of the requests they handle. When the app signs in to the database, Supabase also
              records the IP address it connects from and the app’s technical name and version with your identifier.
              To limit misuse, the database counts the pictures each identifier sends and removes in a day, and the
              pictures everyone sends in total. These services may process data outside the country you live in.
            </p>
            <p>
              Today the app only keeps this copy up to date. It doesn’t read it back, so it can’t yet bring your record
              onto a new iPhone.
            </p>
          </div>
        </section>

        <section className={s.row} id="sent">
          <h2>What goes to OpenAI</h2>
          <div className={s.text}>
            <p>
              When you finish your first scan, its five photos go to <strong>OpenAI</strong>: front, both sides, top and
              back. It draws a clear picture of each view from them, and an illustration of you with fuller hair. The
              illustration is not a prediction. Later scans are never sent to OpenAI. If you start over before the setup
              is done and take that first scan again, the new photos are sent too.
            </p>
            <p>
              The app says this right above the button that starts the scan, and tapping it means you agree. There’s no way
              to take a first scan without sending these photos. If you don’t want them sent, tap “Not now” instead.
            </p>
            <p>
              They go through Recrown’s own server, which runs at Vercel. It passes the photos on, brings the pictures back
              and keeps no copy of either. Along with them the app sends the App Store’s signed record of your copy of
              Recrown, so the server can tell the app from anyone else. That record holds an identifier for your copy, not
              your name. The server uses it to count the pictures drawn in a day.
            </p>
            <p>
              Before a photo is sent, the app saves it afresh, which removes details such as where it was taken. Your
              name, your answers, your plan and your routine log are never sent to OpenAI. As with any internet
              connection, Vercel can see your IP address when the photos are sent. These services may process data
              outside the country you live in. OpenAI does this work under our account with it.
            </p>
            <p>
              The app checks the light and focus of each photo on the iPhone itself. Your face is in these pictures.
              Recrown doesn’t use them to recognize or identify you.
            </p>
            <p>The app does ask Apple about your subscription. That’s covered under Purchases and Apple.</p>
          </div>
        </section>

        <section className={s.row} id="openai">
          <h2>How long OpenAI keeps it</h2>
          <div className={s.text}>
            <p>
              OpenAI keeps logs to look for misuse, normally for up to 30 days. They can include the photos and the
              portraits. It can keep them longer when the law requires it or to protect people from harm. It also scans
              images for child sexual abuse material and keeps any that are flagged for review. By default, OpenAI doesn’t
              train its models on data sent this way.
            </p>
            <p>
              <a href="https://developers.openai.com/api/docs/guides/your-data">How OpenAI handles this data</a>
            </p>
          </div>
        </section>

        <section className={s.row} id="deleting">
          <h2>Deleting your data</h2>
          <div className={s.text}>
            <ul>
              <li>
                <strong>Everything:</strong> in the app, go to Profile and tap “Delete all my data”. That removes it from
                your iPhone and from Recrown’s cloud storage, along with the identifier of your copy, its picture
                counts and what Supabase recorded about its sign-ins.
              </li>
              <li>
                <strong>One scan:</strong> open it and tap “Delete this scan”. Its photos are removed from your iPhone
                and from the cloud storage. Your first scan is what the others are compared against, so it can only be
                deleted along with everything else.
              </li>
              <li>
                <strong>Without Recrown Plus:</strong> Profile opens with a subscription. If you don’t have one, write to{" "}
                <ContactEmail subject="Delete my data" /> with the date and time of your first scan, the name you entered
                and your iPhone model, and we’ll remove your copy from the cloud storage. It isn’t stored under your
                email or your Apple Account, so those details are how we find it. Deleting the app removes the photos
                and answers it stored on your iPhone.
              </li>
            </ul>
            <p>
              The cloud copy is removed over the internet. If your iPhone is offline when you delete, it’s removed the
              next time you open Recrown with a connection, so keep the app until then.{" "}
              <strong>Deleting the app doesn’t remove the cloud copy.</strong> Delete your data in the app first, or
              write to us.
            </p>
            <p>
              The identifier of your copy can stay in your iPhone’s keychain after the app is deleted. If you install
              Recrown again and take a scan, the app uses that identifier again, so your new scans join the copy you
              already had. “Delete all my data” removes the identifier too.
            </p>
            <p>
              <strong>The app can only remove the copy it still holds the identifier for.</strong> If your iPhone
              loses it, for example when you move to a new iPhone and the keychain doesn’t come along, the app can no
              longer reach that copy or remove it. It tells you so in Profile, and asks again before it starts a new
              copy. Delete your data before you move to a new iPhone. To have an earlier copy removed, write to{" "}
              <ContactEmail subject="Delete my data" /> with the date and time of your first scan, the name you entered
              and your iPhone model.
            </p>
            <p>
              Deleting also doesn’t reach the technical logs and backups that Supabase and Cloudflare keep of their
              own services. Those run out on their own schedule.
            </p>
            <p>
              Deleting doesn’t reach older backups of your iPhone. You delete those with Apple, or on the computer that
              holds them. It doesn’t reach copies OpenAI still holds either. To ask about those, write to{" "}
              <ContactEmail subject="Delete my scan data" /> with the date and time of your first scan, and we’ll do
              what we can to have them removed. Your name isn’t sent with the photos, so the time is what helps us find them.
            </p>
            <p>Deleting your data or the app doesn’t cancel a subscription. You do that in your Apple Account settings.</p>
          </div>
        </section>

        <section className={s.row} id="apple">
          <h2>Purchases and Apple</h2>
          <div className={s.text}>
            <p>
              Apple takes the payment for Recrown Plus. Apple doesn’t give us your name or card details. The app asks Apple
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
              Recrown isn’t meant for children under 13. If a child has used it, deleting the app removes the photos and
              answers it stored on the iPhone. Write to us to have the copy in the cloud storage removed as well.
            </p>
          </div>
        </section>

        <section className={s.row} id="contact">
          <h2>Your rights, changes and contact</h2>
          <div className={s.text}>
            <p>
              Depending on where you live, the law may let you ask for a copy of your data, or have it corrected or
              deleted. What the app stores is on your iPhone and in the copy described above: you can see and change it
              in the app, and delete it as set out under Deleting your data. For a copy of what the cloud storage holds,
              an email you’ve sent us, or anything else, write to us.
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
