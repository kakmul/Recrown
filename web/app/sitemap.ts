import type { MetadataRoute } from "next";
import { guides, learnPath, tools } from "@/lib/learn";
import { contactReady, siteUrl } from "@/lib/site";

/** The pages search engines may list. The help pages join once they are no longer drafts. */
export default function sitemap(): MetadataRoute.Sitemap {
  const paths = [
    "/",
    learnPath("guides"),
    ...guides.map((page) => learnPath("guides", page.slug)),
    learnPath("tools"),
    ...tools.map((page) => learnPath("tools", page.slug)),
    ...(contactReady ? ["/support", "/privacy"] : []),
  ];
  return paths.map((path) => ({ url: new URL(path, siteUrl).href }));
}
