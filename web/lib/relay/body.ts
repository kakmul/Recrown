import { Refusal } from "./caller";

/** Vercel takes no request larger than 4.5 MB. */
const mostBytes = 4_500_000;

const tooLarge = () => new Refusal(413, "These photos are too large to send.");

export async function readBytes(request: Request): Promise<ArrayBuffer> {
  if (Number(request.headers.get("content-length") ?? 0) > mostBytes) throw tooLarge();
  const bytes = await request.arrayBuffer();
  if (bytes.byteLength > mostBytes) throw tooLarge();
  return bytes;
}

export async function readObject(request: Request): Promise<Record<string, unknown>> {
  const bytes = await readBytes(request);
  try {
    const value: unknown = JSON.parse(new TextDecoder().decode(bytes));
    if (value && typeof value === "object" && !Array.isArray(value)) return value as Record<string, unknown>;
  } catch {
    // Said below.
  }
  throw new Refusal(400, "Recrown’s server couldn’t read this request.");
}
