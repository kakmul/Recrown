import { readBytes, readObject } from "@/lib/relay/body";
import { identify, Refusal } from "@/lib/relay/caller";
import { count } from "@/lib/relay/limits";

export const maxDuration = 60;

type Context = { params: Promise<{ path: string[] }> };

const base = "https://openapi.tripo3d.ai/v3";

/** What every model is built with. The same settings are in TripoClient, in the app. */
const settings = {
  model: "v3.1-20260211",
  texture: true,
  pbr: false,
  texture_quality: "standard",
  face_limit: 100_000,
};

const unreadable = () => new Refusal(400, "Recrown’s server couldn’t read this request.");

/** A name Tripo gave out, for an uploaded picture or a task. */
function name(value: unknown): string {
  if (typeof value === "string" && /^[\w-]{1,200}$/.test(value)) return value;
  throw unreadable();
}

/** The pictures of a head, one object a view: { "front": "<token>" }. */
function pictures(value: unknown): Record<string, string>[] {
  if (!Array.isArray(value) || value.length < 2 || value.length > 4) throw unreadable();
  return value.map((entry: unknown) => {
    const [[view, token] = [], ...rest] = Object.entries(entry ?? {});
    if (rest.length || !view || !["front", "left", "back", "right"].includes(view)) throw unreadable();
    return { [view]: name(token) };
  });
}

async function send(path: string, init: RequestInit) {
  const key = process.env.TRIPO_API_KEY;
  if (!key) throw new Refusal(503, "The 3D model service isn’t set up.");
  const headers = new Headers(init.headers);
  headers.set("Authorization", `Bearer ${key}`);
  const answer = await fetch(`${base}/${path}`, { ...init, headers, signal: AbortSignal.timeout(55_000) });
  return new Response(await answer.arrayBuffer(), {
    status: answer.status,
    headers: { "Content-Type": answer.headers.get("content-type") ?? "application/json" },
  });
}

function sendObject(path: string, body: object) {
  return send(path, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify(body),
  });
}

async function answer(work: () => Promise<Response>) {
  try {
    return await work();
  } catch (error) {
    // Shaped like Tripo's own errors, which is what the app reads.
    if (error instanceof Refusal) {
      return Response.json({ code: -1, message: error.message }, { status: error.status });
    }
    console.error("tripo:", error instanceof Error ? error.name : "unknown error");
    return Response.json({ code: -1 }, { status: 502 });
  }
}

/**
 * Passes the app's requests on to Tripo with the key that stays on this server: the four calls it
 * takes to build a head and nothing else. Nothing is stored or logged.
 */
export function POST(request: Request, { params }: Context) {
  return answer(async () => {
    const caller = await identify(request);
    switch ((await params).path.join("/")) {
      case "files": {
        const type = request.headers.get("content-type") ?? "";
        if (!type.startsWith("multipart/form-data; boundary=")) throw unreadable();
        const body = await readBytes(request);
        count("upload", caller);
        return send("files", { method: "POST", headers: { "Content-Type": type }, body });
      }
      case "generation/image-to-model": {
        const input = name((await readObject(request)).input);
        count("model", caller);
        return sendObject("generation/image-to-model", { ...settings, input });
      }
      case "generation/multiview-to-model": {
        const inputs = pictures((await readObject(request)).inputs);
        count("model", caller);
        return sendObject("generation/multiview-to-model", { ...settings, inputs });
      }
      case "models/convert": {
        const input = name((await readObject(request)).input);
        count("model", caller);
        return sendObject("models/convert", { input, format: "USDZ" });
      }
      default:
        throw new Refusal(404, "There’s nothing here.");
    }
  });
}

/** How a task is doing. */
export function GET(request: Request, { params }: Context) {
  return answer(async () => {
    await identify(request);
    const { path } = await params;
    if (path.length !== 2 || path[0] !== "tasks") throw new Refusal(404, "There’s nothing here.");
    return send(`tasks/${name(path[1])}`, { method: "GET" });
  });
}
