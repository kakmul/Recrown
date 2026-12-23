// Checks the picture routes against a pretend bucket and a pretend database. Nothing leaves this Mac.
// Run with: node --test cloudflare/photo-worker/worker.test.mjs
//
// How much may be sent in a day is decided in the database (public.photo_gate, in
// supabase/migrations). Here it is only checked that the Worker asks, and does what it is told.
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { beforeEach, test } from 'node:test';

// Cloudflare takes the file as a module; there is no package.json here to tell Node the same.
const source = readFileSync(new URL('./worker.js', import.meta.url));
const { default: worker } = await import('data:text/javascript;base64,' + source.toString('base64'));

const MIA = '11111111-1111-4111-8111-111111111111';
const ZOE = '22222222-2222-4222-8222-222222222222';
const SCAN = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
const OTHER = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb';
const MAX = 6 * 1024 * 1024;

const jpeg = (size = 64) => {
  const bytes = new Uint8Array(size);
  bytes.set([0xff, 0xd8, 0xff, 0xe0]);
  return bytes;
};
const webp = (size = 64) => {
  const bytes = new Uint8Array(size);
  bytes.set(new TextEncoder().encode('RIFF'), 0);
  bytes.set(new TextEncoder().encode('WEBP'), 8);
  return bytes;
};

class Bucket {
  files = new Map();
  pageSize = 1000;
  async put(key, body, options = {}) {
    this.files.set(key, {
      bytes: Buffer.from(await new Response(body).arrayBuffer()),
      type: options.httpMetadata?.contentType,
    });
    return {};
  }
  async delete(keys) {
    // R2 does the same.
    if ([keys].flat().length === 0) throw new Error('The number of keys in the request must be between 1 and 1000 inclusive.');
    for (const key of [keys].flat()) this.files.delete(key);
  }
  async list({ prefix, cursor = '' }) {
    const keys = [...this.files.keys()].filter((key) => key.startsWith(prefix) && key > cursor).sort();
    const page = keys.slice(0, this.pageSize);
    return { objects: page.map((key) => ({ key })), truncated: keys.length > page.length, cursor: page.at(-1) };
  }
  keys = () => [...this.files.keys()].sort();
}

let bucket, env, asked, database;

beforeEach(() => {
  bucket = new Bucket();
  env = { BUCKET: bucket };
  asked = [];
  // The database, standing in. Here a token is simply the id of its person.
  database = (token) =>
    token === 'nobody'
      ? Response.json({ code: 'PGRST301', message: 'JWT invalid' }, { status: 401 })
      : Response.json({ person: token, allowed: true });
  globalThis.fetch = async (url, init = {}) => {
    if (url === 'https://tdcbweijydflveexsyas.supabase.co/rest/v1/rpc/photo_gate') {
      const question = { method: init.method, headers: init.headers, body: JSON.parse(init.body) };
      asked.push(question);
      return database(init.headers.Authorization.slice('Bearer '.length), question.body.doing);
    }
    throw new Error('Unexpected request: ' + url);
  };
});

async function call(method, path, { user = MIA, body, headers = {}, duplex } = {}) {
  const request = new Request('https://photos.test' + path, {
    method,
    body,
    duplex,
    headers: { ...(user ? { Authorization: 'Bearer ' + user } : {}), ...headers },
  });
  return worker.fetch(request, env);
}

const put = (file, body, options) => call('PUT', '/scans/' + SCAN + '/' + file, { body, ...options });

/** A body that comes in pieces, without saying beforehand how large it is. */
const pieces = (count, size) =>
  new ReadableStream({
    pull(controller) {
      if (count-- > 0) controller.enqueue(jpeg(size));
      else controller.close();
    },
  });

test('a photo is kept under the person and the scan, as it was sent', async () => {
  assert.equal((await put('front.jpg', jpeg())).status, 204);
  assert.deepEqual(bucket.keys(), [MIA + '/' + SCAN + '/front.jpg']);
  const kept = bucket.files.get(MIA + '/' + SCAN + '/front.jpg');
  assert.equal(kept.type, 'image/jpeg');
  assert.deepEqual(new Uint8Array(kept.bytes), jpeg());
});

test('a portrait is kept as WebP', async () => {
  assert.equal((await put('ai-portrait-clearLeft.webp', webp())).status, 204);
  assert.equal(bucket.files.get(MIA + '/' + SCAN + '/ai-portrait-clearLeft.webp').type, 'image/webp');
});

test('a photo that comes in pieces is kept whole', async () => {
  assert.equal((await put('front.jpg', pieces(3, 1000), { duplex: 'half' })).status, 204);
  assert.equal(bucket.files.get(MIA + '/' + SCAN + '/front.jpg').bytes.length, 3000);
});

test('the database is asked who it is, with the token and the public key', async () => {
  await put('front.jpg', jpeg());
  await call('DELETE', '/scans/' + SCAN);
  assert.equal(asked.length, 2);
  assert.equal(asked[0].method, 'POST');
  assert.equal(asked[0].headers.Authorization, 'Bearer ' + MIA);
  assert.match(asked[0].headers.apikey, /^sb_publishable_/);
  assert.deepEqual(asked.map((question) => question.body), [{ doing: 'put' }, { doing: 'delete' }]);
});

test('nobody gets in without a sign-in', async () => {
  assert.equal((await put('front.jpg', jpeg(), { user: 'nobody' })).status, 401);
  assert.equal((await call('DELETE', '/scans', { user: 'nobody' })).status, 401);
  // Without a token the database isn't even asked.
  asked = [];
  assert.equal((await put('front.jpg', jpeg(), { user: null })).status, 401);
  assert.equal((await put('front.jpg', jpeg(), { user: null, headers: { Authorization: 'Basic abc' } })).status, 401);
  assert.equal(asked.length, 0);
  assert.deepEqual(bucket.keys(), []);
});

test('trouble at the database is not taken for a bad sign-in', async () => {
  for (const status of [500, 503, 408, 429]) {
    database = () => new Response('', { status });
    assert.equal((await put('front.jpg', jpeg())).status, 503, String(status));
  }
  database = () => {
    throw new Error('no connection');
  };
  assert.equal((await call('DELETE', '/scans')).status, 503);
  assert.deepEqual(bucket.keys(), []);
});

test('someone the database no longer knows is a bad sign-in', async () => {
  // Deleted, with a token that still runs: the database answers with nothing.
  database = () => Response.json(null);
  assert.equal((await put('front.jpg', jpeg())).status, 401);
  database = () => new Response('', { status: 403 });
  assert.equal((await put('front.jpg', jpeg())).status, 401);
  // The question itself isn't known there, as before the database is set up.
  database = () => Response.json({ code: 'PGRST202' }, { status: 404 });
  assert.equal((await put('front.jpg', jpeg())).status, 401);
  // An answer that names nobody, or isn't an answer.
  database = () => Response.json({ person: 'someone', allowed: true });
  assert.equal((await put('front.jpg', jpeg())).status, 401);
  database = () => new Response('<html>');
  assert.equal((await put('front.jpg', jpeg())).status, 401);
  assert.deepEqual(bucket.keys(), []);
});

test('the folder is the person the database names, whatever case it writes them in', async () => {
  database = () => Response.json({ person: MIA.toUpperCase(), allowed: true });
  assert.equal((await put('front.jpg', jpeg(), { user: 'a-token' })).status, 204);
  assert.deepEqual(bucket.keys(), [MIA + '/' + SCAN + '/front.jpg']);
});

test('one person never reaches another person’s pictures', async () => {
  await put('front.jpg', jpeg());
  assert.equal((await call('DELETE', '/scans/' + SCAN, { user: ZOE })).status, 204);
  assert.equal((await call('DELETE', '/scans', { user: ZOE })).status, 204);
  assert.deepEqual(bucket.keys(), [MIA + '/' + SCAN + '/front.jpg']);
  // Nor by naming them in the path.
  assert.equal((await call('PUT', '/scans/' + MIA + '/front.jpg', { user: ZOE, body: jpeg() })).status, 204);
  assert.deepEqual(bucket.keys(), [MIA + '/' + SCAN + '/front.jpg', ZOE + '/' + MIA + '/front.jpg']);
});

test('only the names the app uses are taken', async () => {
  for (const path of [
    '/scans/' + SCAN + '/selfie.jpg',
    '/scans/' + SCAN + '/front.png',
    '/scans/' + SCAN + '/ai-portrait-other.webp',
    '/scans/' + SCAN + '/toString',
    '/scans/not-a-scan/front.jpg',
    '/scans/' + SCAN.toUpperCase() + '/front.jpg',
    '/scans/..%2F' + ZOE + '/front.jpg',
  ]) {
    assert.equal((await call('PUT', path, { body: jpeg() })).status, 400, path);
  }
  assert.equal((await call('DELETE', '/scans/not-a-scan')).status, 400);
  assert.equal((await call('PUT', '/scans/' + SCAN + '/front.jpg/more', { body: jpeg() })).status, 404);
  assert.equal((await call('DELETE', '/photos')).status, 404);
  assert.equal((await call('DELETE', '/')).status, 404);
  assert.equal(asked.length, 0, 'The database is not asked about these.');
  assert.deepEqual(bucket.keys(), []);
});

test('a picture has to be what its name says', async () => {
  assert.equal((await put('front.jpg', webp())).status, 400);
  assert.equal((await put('ai-portrait-clear.webp', jpeg())).status, 400);
  assert.equal((await put('front.jpg', new TextEncoder().encode('<html>'))).status, 400);
  assert.equal((await put('front.jpg', new Uint8Array(0))).status, 400);
  assert.equal((await put('front.jpg', new Uint8Array([0xff, 0xd8]))).status, 400);
  assert.equal((await put('front.jpg')).status, 400);
  assert.deepEqual(bucket.keys(), []);
});

test('a picture that is too large is turned down', async () => {
  assert.equal((await put('front.jpg', jpeg(MAX + 1))).status, 413);
  assert.equal((await put('front.jpg', jpeg(MAX))).status, 204);
  bucket.files.clear();

  // One that says so is not asked about, nor read.
  asked = [];
  assert.equal((await put('front.jpg', jpeg(), { headers: { 'Content-Length': String(MAX + 1) } })).status, 413);
  assert.equal(asked.length, 0);

  // One that doesn't say how large it is stops being read once it is too large.
  let sent = 0;
  const endless = new ReadableStream({
    pull(controller) {
      sent += 1;
      controller.enqueue(jpeg(1024 * 1024));
    },
  });
  assert.equal((await put('front.jpg', endless, { duplex: 'half' })).status, 413);
  assert.ok(sent < 20, 'It read ' + sent + ' MB of a picture that may be 6.');
  assert.deepEqual(bucket.keys(), []);
});

test('deleting a scan removes its pictures and nothing else', async () => {
  await put('front.jpg', jpeg());
  await put('ai-portrait-clear.webp', webp());
  await call('PUT', '/scans/' + OTHER + '/front.jpg', { body: jpeg() });
  await put('front.jpg', jpeg(), { user: ZOE });

  assert.equal((await call('DELETE', '/scans/' + SCAN)).status, 204);
  assert.deepEqual(bucket.keys(), [MIA + '/' + OTHER + '/front.jpg', ZOE + '/' + SCAN + '/front.jpg']);
  // A second time, with nothing left to remove.
  assert.equal((await call('DELETE', '/scans/' + SCAN)).status, 204);
});

test('deleting everything removes all of one person’s pictures, in pages', async () => {
  bucket.pageSize = 2;
  for (const file of ['front.jpg', 'left.jpg', 'right.jpg', 'top.jpg', 'back.jpg']) await put(file, jpeg());
  await call('PUT', '/scans/' + OTHER + '/front.jpg', { body: jpeg() });
  await put('front.jpg', jpeg(), { user: ZOE });

  assert.equal((await call('DELETE', '/scans')).status, 204);
  assert.deepEqual(bucket.keys(), [ZOE + '/' + SCAN + '/front.jpg']);
  assert.equal((await call('DELETE', '/scans')).status, 204);
});

test('only saving and deleting are answered, and nothing is read back', async () => {
  await put('front.jpg', jpeg());
  asked = [];
  assert.equal((await call('GET', '/scans/' + SCAN + '/front.jpg')).status, 405);
  assert.equal((await call('HEAD', '/scans/' + SCAN + '/front.jpg')).status, 405);
  assert.equal((await call('POST', '/scans/' + SCAN + '/front.jpg', { body: jpeg() })).status, 405);
  assert.equal((await call('DELETE', '/scans/' + SCAN + '/front.jpg')).status, 405);
  assert.equal((await call('GET', '/scans/' + SCAN)).status, 405);
  assert.equal((await call('GET', '/scans')).status, 405);
  assert.equal((await call('PUT', '/scans/' + SCAN, { body: jpeg() })).status, 405);
  assert.equal((await call('PUT', '/scans', { body: jpeg() })).status, 405);
  assert.equal(asked.length, 0, 'The database is not asked about these.');
  assert.deepEqual(bucket.keys(), [MIA + '/' + SCAN + '/front.jpg']);
});

test('once the database says it is enough for today, nothing more is saved or removed', async () => {
  await put('front.jpg', jpeg());
  database = (token) => Response.json({ person: token, allowed: false });
  assert.equal((await put('left.jpg', jpeg())).status, 429);
  assert.equal((await call('DELETE', '/scans/' + SCAN)).status, 429);
  assert.equal((await call('DELETE', '/scans')).status, 429);
  assert.deepEqual(bucket.keys(), [MIA + '/' + SCAN + '/front.jpg']);

  // An answer that doesn't say yes is a no.
  database = (token) => Response.json({ person: token });
  assert.equal((await put('left.jpg', jpeg())).status, 429);
  database = (token) => Response.json({ person: token, allowed: 'yes' });
  assert.equal((await put('left.jpg', jpeg())).status, 429);
  assert.deepEqual(bucket.keys(), [MIA + '/' + SCAN + '/front.jpg']);
});
