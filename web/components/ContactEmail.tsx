import { site } from "@/lib/site";

/** The contact address as a link, or a plain stand-in while there isn't one. */
export function ContactEmail({ subject }: { subject?: string }) {
  const { email } = site.contact;
  if (!email) return <span>[contact email]</span>;
  return <a href={`mailto:${email}${subject ? `?subject=${encodeURIComponent(subject)}` : ""}`}>{email}</a>;
}
