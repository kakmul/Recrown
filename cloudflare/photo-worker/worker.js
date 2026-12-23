// Picture storage for Recrown, deployed as the Cloudflare Worker "recrown-photos".
// The app sends its Supabase sign-in token. This asks the database whose token it is and whether
// they may send or remove something now (public.photo_gate, in supabase/migrations), and keeps each
// person's pictures under their own user id in a private R2 bucket (binding: BUCKET), laid out the
// way the app keeps them on the phone: <user id>/<scan id>/<file>.
// Nothing secret lives here or in the app: the Supabase key below is the public one, and the bucket
// has no keys of its own to hand out.
//
//   PUT    /scans/<scan id>/<file>   save a picture
//   DELETE /scans/<scan id>          remove every picture of that scan
//   DELETE /scans                    remove every picture of this person ("Delete all my data")
//
// <file> is one of the names in FILES: the five photos of a scan, and the pictures AI drew of a
// first scan. The rows that describe them are in Supabase (supabase/migrations). Nothing is read
// back here: the phone has the pictures.
//
// Answers: 204 done, 400 not a name or a picture this takes, 401 no sign-in the database knows,
// 404 and 405 no such route, 413 too large, 429 enough for today, 503 the database can't be asked.

const SUPABASE_URL = 'https://tdcbweijydflveexsyas.supabase.co';
const SUPABASE_PUBLISHABLE_KEY = 'sb_publishable_ebQS1ZSDK5b3JpBPHDJlaA_3RBwd_zW';

// A photo is a JPEG of at most 2048 pixels a side, a portrait a WebP of 1024 by 1536: a few MB at most.
const MAX_BYTES = 6 * 1024 * 1024;

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/;

const JPEG = 'image/jpeg';
const WEBP = 'image/webp';
const FILES = {
  'front.jpg': JPEG,
  'left.jpg': JPEG,
  'right.jpg': JPEG,
  'top.jpg': JPEG,
  'back.jpg': JPEG,
  'ai-portrait-clear.webp': WEBP,
  'ai-portrait-fuller.webp': WEBP,
  'ai-portrait-clearLeft.webp': WEBP,
  'ai-portrait-clearRight.webp': WEBP,
  'ai-portrait-clearTop.webp': WEBP,
  'ai-portrait-clearBack.webp': WEBP,
};

const empty = (status) => new Response(null, { status });

/** The database couldn't be asked. That says nothing about anyone's sign-in. */
class Unreachable extends Error {}

/**
 * Asks the database who a request comes from and whether they may do this now. It counts what
 * each person sends and removes in a day, and what everyone sends, so nobody can fill the bucket.
 * Null without a sign-in it knows.
 */
async function gate(request, doing) {
  const authorization = request.headers.get('Authorization') || '';
  if (!authorization.startsWith('Bearer ')) return null;
  const response = await fetch(SUPABASE_URL + '/rest/v1/rpc/photo_gate', {
    method: 'POST',
    headers: { apikey: SUPABASE_PUBLISHABLE_KEY, Authorization: authorization, 'Content-Type': 'application/json' },
    body: JSON.stringify({ doing }),
  }).catch(() => null);
  if (!response || response.status >= 500 || response.status === 408 || response.status === 429) throw new Unreachable();
  if (!response.ok) return null;
  // Empty for someone who was deleted while their token still runs.
  const answer = await response.json().catch(() => null);
  const person = String((answer && answer.person) || '').toLowerCase();
  if (!UUID.test(person)) return null;
  return { person, allowed: answer.allowed === true };
}

/** The body of a request, or null once it turns out larger than `most`, whatever its headers said. */
async function readUpTo(request, most) {
  if (!request.body) return new Uint8Array(0);
  const reader = request.body.getReader();
  const chunks = [];
  let size = 0;
  for (;;) {
    const { done, value } = await reader.read();
    if (done) break;
    size += value.byteLength;
    if (size > most) {
      await reader.cancel().catch(() => {});
      return null;
    }
    chunks.push(value);
  }
  const bytes = new Uint8Array(size);
  let at = 0;
  for (const chunk of chunks) {
    bytes.set(chunk, at);
    at += chunk.byteLength;
  }
  return bytes;
}

async function deleteFolder(bucket, folder) {
  let cursor;
  do {
    const page = await bucket.list({ prefix: folder + '/', cursor });
    // R2 turns down a delete with nothing in it.
    if (page.objects.length) await bucket.delete(page.objects.map((object) => object.key));
    cursor = page.truncated ? page.cursor : undefined;
  } while (cursor);
}

/** Anyone can send something here, so it has to be the kind of picture its name says it is. */
function isPicture(bytes, type) {
  const text = (from, to) => String.fromCharCode(...bytes.subarray(from, to));
  return type === JPEG ? text(0, 3) === '\xff\xd8\xff' : text(0, 4) === 'RIFF' && text(8, 12) === 'WEBP';
}

// ---- Routes --------------------------------------------------------------------------------

export default {
  async fetch(request, env) {
    const path = new URL(request.url).pathname;
    const match = path.match(/^\/scans(?:\/([^/]+)(?:\/([^/]+))?)?$/);
    if (!match) return empty(404);
    const [, scanId, file] = match;
    if (scanId !== undefined && !UUID.test(scanId)) return empty(400);
    if (file !== undefined && !Object.hasOwn(FILES, file)) return empty(400);
    // A picture is saved, a scan or everything is removed. Nothing else is answered.
    const doing = file ? 'put' : 'delete';
    if (request.method !== doing.toUpperCase()) return empty(405);
    // One that says it is too large is turned away before anyone is asked about it.
    if (file && Number(request.headers.get('Content-Length') || 0) > MAX_BYTES) return empty(413);

    let caller;
    try {
      caller = await gate(request, doing);
    } catch (error) {
      if (error instanceof Unreachable) return empty(503);
      throw error;
    }
    if (!caller) return empty(401);
    if (!caller.allowed) return empty(429);
    // The folder always comes from the verified token, never from the request.
    const folder = caller.person + (scanId ? '/' + scanId : '');

    if (!file) {
      await deleteFolder(env.BUCKET, folder);
      return empty(204);
    }

    const type = FILES[file];
    const body = await readUpTo(request, MAX_BYTES);
    if (!body) return empty(413);
    if (!isPicture(body, type)) return empty(400);
    await env.BUCKET.put(folder + '/' + file, body, { httpMetadata: { contentType: type } });
    return empty(204);
  },
};
