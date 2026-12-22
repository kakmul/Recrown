import type { Metadata } from "next";
import { contactReady, site } from "./site";

/** The head of a help page. It is kept out of search engines while it is still a draft. */
export function helpMetadata(path: string, name: string, description: string): Metadata {
  const title = `${name} | ${site.name}`;
  return {
    title,
    description,
    alternates: { canonical: path },
    openGraph: {
      type: "website",
      siteName: site.name,
      title,
      description,
      url: path,
      // Setting openGraph here drops the picture app/opengraph-image.jpg gives the home page.
      images: { url: "/opengraph-image.jpg", width: 1200, height: 630 },
    },
    robots: contactReady ? undefined : { index: false },
  };
}
