import s from "./DataPath.module.css";

const stops = [
  {
    where: "Your iPhone",
    what: "Your scans, your plan and your routine log are stored here. There’s no account to create, and you can delete it all at any time.",
  },
  {
    where: "OpenAI",
    what: "Gets the five photos of a scan and draws four portraits from them: front, both sides and back.",
  },
  {
    where: "Tripo",
    what: "Gets those four portraits and builds the 3D model, which comes back to your iPhone.",
  },
];

export function DataPath() {
  return (
    <section className={`band ${s.data}`} aria-labelledby="data-title">
      <div className={s.head}>
        <h2 id="data-title">Where your photos go.</h2>
        <p className="lede">
          They’re pictures of your own head, so you should know. Building a 3D model takes two outside services, reached
          through Recrown’s own server, which keeps no copy. The rest stays with you.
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
        Because AI draws those portraits, the model can differ from how you really look. Use it to look around, and use
        your own photos to compare.
      </p>
    </section>
  );
}
