import s from "./DataPath.module.css";

const stops = [
  {
    where: "Your iPhone",
    what: "Your scans, your plan and your routine log are stored here, and in your iPhone’s backup if you make one. There’s no account to create.",
  },
  {
    where: "Recrown’s cloud storage",
    what: "Once you take a scan, a copy of your photos, name, answers and routine log is kept here. Deleting your data in the app removes it here too.",
  },
  {
    where: "OpenAI",
    what: "Gets the photos of your first scan and draws your AI portraits from them. Later scans are never sent to it.",
  },
];

export function DataPath() {
  return (
    <section className={`band ${s.data}`} aria-labelledby="data-title">
      <div className={s.head}>
        <h2 id="data-title">Where your photos go.</h2>
        <p className="lede">
          They’re pictures of your own head, so you should know. Recrown stores them on your iPhone and checks their light
          and focus there. Once you take a scan, it keeps a copy in its own cloud storage, and the photos of your first
          scan also go to one outside service.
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
        If you subscribe, Apple takes the payment. Apple doesn’t give us your name or your card details.
      </p>
    </section>
  );
}
