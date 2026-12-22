import { readObject } from "@/lib/relay/body";
import { identify, Refusal } from "@/lib/relay/caller";
import { count } from "@/lib/relay/limits";
import { cutouts, small, views } from "@/lib/relay/prompts";

/** A picture can take a couple of minutes to draw. */
export const maxDuration = 300;

/** A JPEG in base64: the first three bytes of the file are always the same. */
const jpeg = /^\/9j\/[A-Za-z0-9+/]+={0,2}$/;

/** A WebP in base64, which starts with "RIFF". A portrait that is drawn again comes in as one. */
const webp = /^UklGR[A-Za-z0-9+/]+={0,2}$/;

function dataUrl(picture: string) {
  return `data:image/${picture.startsWith("UklGR") ? "webp" : "jpeg"};base64,${picture}`;
}

/**
 * Has OpenAI draw one view of a head from a scan's photos, with the key that stays on this
 * server. The app only names the view and sends the photos; what is asked of the model is
 * settled here. Nothing is stored or logged.
 */
export async function POST(request: Request) {
  try {
    const caller = await identify(request);
    const { view, photos } = await readObject(request);
    const prompt = typeof view === "string" && Object.hasOwn(views, view) ? views[view] : undefined;
    if (
      !prompt ||
      !Array.isArray(photos) ||
      photos.length < 1 ||
      photos.length > 5 ||
      !photos.every((photo): photo is string => typeof photo === "string" && (jpeg.test(photo) || webp.test(photo)))
    ) {
      throw new Refusal(400, "Recrown’s server couldn’t read this request.");
    }
    const key = process.env.OPENAI_API_KEY;
    if (!key) throw new Refusal(503, "The picture service isn’t set up.");
    count("portrait", caller);

    const answer = await fetch("https://api.openai.com/v1/images/edits", {
      method: "POST",
      headers: { Authorization: `Bearer ${key}`, "Content-Type": "application/json" },
      body: JSON.stringify({
        model: "gpt-image-2.6-sunburst",
        prompt,
        images: photos.map((photo) => ({ image_url: dataUrl(photo) })),
        size: "1024x1536",
        quality: small.has(view as string) ? "medium" : "high",
        ...(cutouts.has(view as string)
          ? { output_format: "webp", output_compression: 95, background: "transparent" }
          : { output_format: "jpeg", background: "opaque" }),
        n: 1,
      }),
      signal: AbortSignal.timeout(285_000),
    });
    const body = await answer.json();
    if (!answer.ok) {
      return Response.json(
        { error: { code: body?.error?.code ?? null, message: body?.error?.message ?? null } },
        { status: answer.status },
      );
    }
    return Response.json({ data: [{ b64_json: body?.data?.[0]?.b64_json }] });
  } catch (error) {
    if (error instanceof Refusal) {
      return Response.json({ error: { message: error.message } }, { status: error.status });
    }
    console.error("portraits:", error instanceof Error ? error.name : "unknown error");
    return Response.json({ error: { message: null } }, { status: 502 });
  }
}
