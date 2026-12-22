/** Everything about the site that changes outside the design lives here. */
export const site = {
  name: "Recrown",
  title: "Recrown: Hair Loss Tracker & 3D Hair Scan for iPhone",
  description:
    "Track hair loss and hair growth with five guided photos and a 3D scan of your head. Your first scan is free. No account and no friends to invite.",
  /**
   * The App Store page. While this is null every download button reads "Coming soon";
   * set it to the live link, such as "https://apps.apple.com/us/app/recrown/id6850541370",
   * once the app is out.
   */
  appStoreUrl: null as string | null,
  /**
   * Where people can write, and who runs Recrown, printed on /privacy and /support.
   * Without an email both pages carry a draft notice, stay out of search engines and
   * aren't linked from the footer. The owner's name is left out while it is null.
   */
  contact: {
    owner: null as string | null,
    email: "mularenatiket@gmail.com" as string | null,
  },
  /** Change this whenever the text of /privacy changes. */
  privacyUpdated: "December 22, 2026",
  termsUrl: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/",
  /** Keep these the same as the subscriptions in App Store Connect. */
  prices: {
    yearly: { price: "$39.99", perMonth: "$3.33", trialDays: 7, saving: "Save 66%" },
    monthly: { price: "$9.99" },
  },
  minimumIOS: "17",
} as const;

/** On Vercel this is the production domain; anywhere else, the local server. */
const host = process.env.VERCEL_PROJECT_PRODUCTION_URL;
export const siteUrl = host ? `https://${host}` : "http://localhost:3000";

/** True once /privacy and /support give people somewhere to write and can be published. */
export const contactReady = Boolean(site.contact.email);

export const angles = [
  {
    id: "front",
    short: "Front",
    title: "Front",
    shows: "Hairline and temples",
    how: "Face the camera and lift your hair off your forehead.",
  },
  {
    id: "left",
    short: "Left",
    title: "Left side",
    shows: "Left temple",
    how: "Turn your head so the camera sees your left side, from temple to ear.",
  },
  {
    id: "right",
    short: "Right",
    title: "Right side",
    shows: "Right temple",
    how: "Turn the other way, from temple to ear.",
  },
  {
    id: "top",
    short: "Top",
    title: "Top",
    shows: "Top and crown",
    how: "Hold the phone above your head, pointing down at your crown.",
  },
  {
    id: "back",
    short: "Back",
    title: "Back",
    shows: "Back of the head",
    how: "Hold the phone behind your head, about an arm’s length away.",
  },
] as const;
