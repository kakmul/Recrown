import Image from "next/image";
import Link from "next/link";
import type { ReactNode } from "react";
import h from "@/app/(help)/help.module.css";
import { factsChecked, learnPage, learnPath, type Kind } from "@/lib/learn";
import { site, siteUrl } from "@/lib/site";
import s from "./learn.module.css";

/** A heading on the left, its text on the right. */
export function Row({ title, children }: { title: string; children: ReactNode }) {
  return (
    <section className={h.row}>
      <h2>{title}</h2>
      <div className={h.text}>{children}</div>
    </section>
  );
}

/** Things that happen in order, each with its moment in large type. */
export function Stages({ items }: { items: { when: string; what: ReactNode }[] }) {
  return (
    <ol className={s.stages}>
      {items.map((item) => (
        <li key={item.when}>
          <strong>{item.when}</strong>
          <p>{item.what}</p>
        </li>
      ))}
    </ol>
  );
}

export function Table({ caption, heads, rows }: { caption: string; heads: string[]; rows: ReactNode[][] }) {
  return (
    <table className={`${h.table} ${s.table}`}>
      <caption>{caption}</caption>
      <thead>
        <tr>
          {heads.map((head) => (
            <th key={head} scope="col">
              {head}
            </th>
          ))}
        </tr>
      </thead>
      <tbody>
        {rows.map((row, i) => (
          <tr key={i}>
            {row.map((cell, j) =>
              j === 0 ? (
                <th key={j} scope="row">
                  {cell}
                </th>
              ) : (
                <td key={j} data-label={heads[j]}>
                  {cell}
                </td>
              ),
            )}
          </tr>
        ))}
      </tbody>
    </table>
  );
}

/** Where the medical facts come from. Every guide that states one lists it here. */
const library = {
  label: ["Minoxidil 5% foam for men, drug label", "DailyMed, U.S. National Library of Medicine", "https://dailymed.nlm.nih.gov/dailymed/drugInfo.cfm?setid=6cfa4553-1d0a-41eb-9059-83b8fac6ddd0"],
  shedding: ["Do you have hair loss or hair shedding?", "American Academy of Dermatology", "https://www.aad.org/public/diseases/hair-loss/insider/shedding"],
  signs: ["Hair loss: Signs and symptoms", "American Academy of Dermatology", "https://www.aad.org/public/diseases/hair-loss/insider/begin"],
  causes: ["Hair loss: Who gets and causes", "American Academy of Dermatology", "https://www.aad.org/public/diseases/hair-loss/causes/18-causes"],
  diagnosis: ["Hair loss: Diagnosis and treatment", "American Academy of Dermatology", "https://www.aad.org/public/diseases/hair-loss/treatment/diagnosis-treat"],
  male: ["What is male pattern hair loss, and can it be treated?", "American Academy of Dermatology", "https://www.aad.org/public/diseases/hair-loss/treatment/male-pattern-hair-loss-treatment"],
  female: ["Thinning hair and hair loss: Could it be female pattern hair loss?", "American Academy of Dermatology", "https://www.aad.org/public/diseases/hair-loss/types/female-pattern"],
  transplant: ["A hair transplant can give you permanent, natural-looking results", "American Academy of Dermatology", "https://www.aad.org/public/diseases/hair-loss/treatment/transplant"],
  medline: ["Hair loss", "MedlinePlus, U.S. National Library of Medicine", "https://medlineplus.gov/ency/article/003246.htm"],
  medlineMale: ["Male pattern baldness", "MedlinePlus, U.S. National Library of Medicine", "https://medlineplus.gov/ency/article/001177.htm"],
  cleveland: ["Hair Transplant", "Cleveland Clinic", "https://my.clevelandclinic.org/health/treatments/21519-hair-transplant"],
  growth: ["How fast does hair grow?", "Medical News Today", "https://www.medicalnewstoday.com/articles/326764"],
} as const;

export type Source = keyof typeof library;

export function Sources({ from }: { from: Source[] }) {
  return (
    <Row title="Sources">
      <ul>
        {from.map((key) => {
          const [title, publisher, url] = library[key];
          return (
            <li key={key}>
              <a href={url}>{title}</a>, {publisher}
            </li>
          );
        })}
      </ul>
      <p className={`note ${s.soft}`}>
        Checked on <time dateTime={factsChecked.iso}>{factsChecked.text}</time>. This page is general information, written
        by the makers of Recrown and not by a doctor. It can’t tell you what is causing your hair loss or which treatment
        is right for you.
      </p>
    </Row>
  );
}

/** Links to the pages a reader may want next. */
export function Next({ kind, slug }: { kind: Kind; slug: string }) {
  const page = learnPage(kind, slug);
  const lists = [
    ["Free tools", "tools", page.tools],
    ["Guides", "guides", page.guides],
  ] as const;
  return (
    <nav className={s.next} aria-label="Related pages">
      {lists.map(([title, shelf, slugs]) => (
        <div key={shelf}>
          <h2>{title}</h2>
          <Shelf kind={shelf} slugs={slugs} />
        </div>
      ))}
    </nav>
  );
}

/** Pages as large lines of type, each with one line about it. */
export function Shelf({ kind, slugs }: { kind: Kind; slugs: readonly string[] }) {
  return (
    <ul className={s.shelf}>
      {slugs.map((slug) => {
        const page = learnPage(kind, slug);
        return (
          <li key={slug}>
            <Link href={learnPath(kind, slug)}>
              <strong>{page.name}</strong>
              <span>{page.card}</span>
              <svg width="22" height="22" viewBox="0 0 22 22" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
                <path d="M4 11h14M12 5l6 6-6 6" />
              </svg>
            </Link>
          </li>
        );
      })}
    </ul>
  );
}

/** What search engines read about a page, plus its place in the site. */
export function PageData({ kind, slug }: { kind: Kind; slug: string }) {
  const page = learnPage(kind, slug);
  const url = new URL(learnPath(kind, slug), siteUrl).href;
  const maker = { "@type": "Organization", name: site.name, url: siteUrl };
  const about =
    kind === "guides"
      ? {
          "@type": "Article",
          headline: page.title,
          description: page.description,
          mainEntityOfPage: url,
          image: new URL("/opengraph-image.jpg", siteUrl).href,
          datePublished: factsChecked.iso,
          dateModified: factsChecked.iso,
          author: maker,
          publisher: maker,
        }
      : {
          "@type": "WebApplication",
          name: page.name,
          description: page.description,
          url,
          applicationCategory: "UtilitiesApplication",
          operatingSystem: "Any",
          offers: { "@type": "Offer", price: "0", priceCurrency: "USD" },
          publisher: maker,
        };
  const trail = {
    "@type": "BreadcrumbList",
    itemListElement: [
      [kind === "guides" ? "Guides" : "Free tools", new URL(learnPath(kind), siteUrl).href],
      [page.name, url],
    ].map(([name, item], i) => ({ "@type": "ListItem", position: i + 1, name, item })),
  };
  const data = { "@context": "https://schema.org", "@graph": [about, trail] };
  return <script type="application/ld+json" dangerouslySetInnerHTML={{ __html: JSON.stringify(data).replace(/</g, "\\u003c") }} />;
}

/** One of the example photos used across the site. `opening` is for the ones at the top of a page. */
export function Example({ scan = "baseline", view, alt, opening }: { scan?: "baseline" | "latest"; view: string; alt: string; opening?: boolean }) {
  return (
    <Image
      src={`/scan/${scan}/${view}.webp`}
      alt={alt}
      width={900}
      height={1200}
      sizes="(max-width: 800px) 46vw, 300px"
      loading={opening ? "eager" : "lazy"}
    />
  );
}

/** The dark opening of a guide, then its text, sources and links. */
export function Guide({
  slug,
  lede,
  picture,
  note,
  sources,
  children,
}: {
  slug: string;
  lede: ReactNode;
  picture: ReactNode;
  /** A caption for the picture, such as that it is an example. */
  note?: string;
  sources: Source[];
  children: ReactNode;
}) {
  const page = learnPage("guides", slug);
  return (
    <article>
      <PageData kind="guides" slug={slug} />
      <div className={s.top}>
        <div>
          <p className={s.trail}>
            <Link href="/guides">Guides</Link>
          </p>
          <h1>{page.name}</h1>
          <p className="lede">{lede}</p>
        </div>
        <figure className={s.picture}>
          <div>{picture}</div>
          {note && <figcaption className="note">{note}</figcaption>}
        </figure>
      </div>
      <div className={h.body}>
        {children}
        <Sources from={sources} />
      </div>
      <Next kind="guides" slug={slug} />
    </article>
  );
}

/** A free tool on the dark stage, then how to use it. */
export function Tool({
  slug,
  lede,
  tool,
  sources,
  children,
}: {
  slug: string;
  lede: ReactNode;
  tool: ReactNode;
  sources?: Source[];
  children: ReactNode;
}) {
  const page = learnPage("tools", slug);
  return (
    <article>
      <PageData kind="tools" slug={slug} />
      <div className={s.open}>
        <div className={s.intro}>
          <p className={s.trail}>
            <Link href="/tools">Free tools</Link>
          </p>
          <h1>{page.name}</h1>
          <p className="lede">{lede}</p>
        </div>
        {tool}
      </div>
      <div className={`${h.body} ${s.about}`}>
        {children}
        {sources && <Sources from={sources} />}
      </div>
      <Next kind="tools" slug={slug} />
    </article>
  );
}
