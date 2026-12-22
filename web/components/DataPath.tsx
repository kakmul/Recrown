import s from "./DataPath.module.css";

const stops = [
  {
    where: "Your iPhone",
    what: "Your scans, your plan and your routine log are stored here. There’s no account to create, and you can delete it all at any time.",
  },
  {
    where: "Your backup",
    what: "If you back up your iPhone, the backup includes your scans. Apple keeps it, or the computer you back up to.",
  },
  {
    where: "Recrown",
    what: "Gets none of it. The app doesn’t upload your photos, your answers or your routine log.",
  },
];

export function DataPath() {
  return (
    <section className={`band ${s.data}`} aria-labelledby="data-title">
      <div className={s.head}>
        <h2 id="data-title">Where your photos go.</h2>
        <p className="lede">
          They’re pictures of your own head, so you should know. Recrown stores them on your iPhone and checks their light
          and focus there too. They aren’t sent to us or to any AI service.
        </p>
      </div>
      <ol className={s.path}>
        {stops.map((stop) => (
          <li key={stop.where}>
            <h3>{stop.where}</h3>
            <p>{stop.what}</p>
          </li>
        ))}
      </ol>
      <p className={`note ${s.fine}`}>
        If you subscribe, Apple takes the payment. We don’t get your name or your card details.
      </p>
    </section>
  );
}
