import test from 'node:test';
import assert from 'node:assert/strict';
import http from 'node:http';
import { fork } from 'node:child_process';
import { once } from 'node:events';
import { Readable } from 'node:stream';
import { publicAddress, publicTarget, rewritePlaylist } from './network.mjs';
import { contentIdentity, providerEntry, ResolverQueue } from './resolver.mjs';
import { applyByteRange, loadMedia, mediaContentType } from './media.mjs';
import { MediaCache } from './media-cache.mjs';

test('rejects private, mapped and reserved addresses', async () => {
  for (const ip of ['127.0.0.1', '10.0.0.1', '192.168.1.1', '169.254.169.254', '::1', '::ffff:127.0.0.1', 'fc00::1', '0.0.0.0']) assert.equal(publicAddress(ip), false, ip);
  assert.equal(publicAddress('8.8.8.8'), true);
  await assert.rejects(publicTarget('https://127.0.0.1/file'));
  await assert.rejects(publicTarget('http://example.com/file'));
  await assert.rejects(publicTarget('https://example.com:8000/file'));
});
test('rewrites variant, segment and key URLs without exposing upstream tokens', () => {
  const urls = [];
  const result = rewritePlaylist('#EXTM3U\n#EXT-X-KEY:METHOD=AES-128,URI="key?token=secret"\n#EXTINF:5,\nchunk.ts\n', 'https://cdn.test/path/index.m3u8', url => { urls.push(url); return `/opaque/${urls.length}`; });
  assert.equal(urls[0], 'https://cdn.test/path/key?token=secret');
  assert.equal(urls[1], 'https://cdn.test/path/chunk.ts');
  assert.ok(result.includes('URI="/opaque/1"'));
  assert.ok(!result.includes('secret'));
});
test('identity rejects Player 2 and invalid episode data', () => {
  assert.throws(() => contentIdentity({ provider: 'vidsrc', type: 'movie', id: 1 }));
  assert.throws(() => contentIdentity({ provider: 'cinesrc', type: 'tv', id: 1, season: -1, episode: 2 }));
  assert.equal(contentIdentity({ provider: 'cinesrc', type: 'tv', id: 1, season: 2, episode: 3 }), 'cinesrc:tv:1:2:3');
});
test('VidRock endpoints and cache identities remain provider-specific', async () => {
  const episode = { provider: 'vidrock', type: 'tv', id: 322430, season: 1, episode: 1 };
  assert.equal(providerEntry(episode).href, 'https://vidrock.net/tv/322430/1/1');
  assert.equal(providerEntry({ provider: 'vidrock', type: 'movie', id: 123 }).href, 'https://vidrock.net/movie/123');
  assert.notEqual(contentIdentity(episode), contentIdentity({ ...episode, provider: 'cinesrc' }));
  const providers = [];
  const queue = new ResolverQueue(async input => { providers.push(input.provider); return { resolvedAt: Date.now(), provider: input.provider }; });
  await queue.get(episode);
  await queue.get({ ...episode, provider: 'cinesrc' });
  assert.deepEqual(providers, ['vidrock', 'cinesrc']);
});

function response(statusCode, body, headers = {}) {
  const stream = Readable.from([body]);
  stream.statusCode = statusCode;
  stream.headers = headers;
  return { response: stream, url: new URL('https://cdn.example/opaque') };
}
const ts = Buffer.alloc(376);
ts[0] = ts[188] = 0x47;
test('media retries 502 then returns validated TS despite text/html MIME', async () => {
  const statuses = [502, 503, 200], waits = [];
  const result = await loadMedia('https://cdn.example/opaque', { origin: 'https://vidrock.net' }, {
    fetchResource: async (_, headers) => {
      assert.equal(headers.origin, 'https://vidrock.net');
      const status = statuses.shift();
      return response(status, status === 200 ? ts : Buffer.from('Bad Gateway'), { 'content-type': 'text/html' });
    },
    sleep: async ms => waits.push(ms),
  });
  assert.equal(result.status, 200);
  assert.equal(result.contentType, 'video/mp2t');
  assert.deepEqual(result.body, ts);
  assert.deepEqual(waits, [250, 750]);
});
test('permanent errors are not retried and repeated gateway failures stop at three', async () => {
  for (const status of [403, 404, 502]) {
    let calls = 0;
    const work = loadMedia('https://cdn.example/opaque', {}, {
      fetchResource: async () => { calls++; return response(status, Buffer.alloc(0)); },
      sleep: async () => {},
    });
    if (status === 502) await assert.rejects(work);
    else assert.equal((await work).status, status);
    assert.equal(calls, status === 502 ? 3 : 1);
  }
});
test('byte range is forwarded on retries and Content-Range survives unchanged', async () => {
  let calls = 0;
  const result = await loadMedia('https://cdn.example/opaque', { range: 'bytes=188-375' }, {
    fetchResource: async (_, headers) => {
      assert.equal(headers.range, 'bytes=188-375');
      if (++calls === 1) throw new Error('ECONNRESET');
      return response(206, ts.subarray(188), { 'content-range': 'bytes 188-375/376', 'content-length': '188' });
    },
    sleep: async () => {},
  });
  assert.equal(result.status, 206);
  assert.equal(result.headers['content-range'], 'bytes 188-375/376');
  assert.equal(result.body.length, 188);
});
test('ignored upstream ranges become correct partial responses for native seeking', () => {
  const media = { status: 200, contentType: 'video/mp2t', body: ts, headers: {} };
  const part = applyByteRange(media, 'bytes=188-');
  assert.equal(part.status, 206);
  assert.equal(part.headers['content-range'], 'bytes 188-375/376');
  assert.equal(part.body.length, 188);
  assert.equal(applyByteRange(media, 'bytes=999-').status, 416);
  assert.equal(applyByteRange(media, 'bytes=20-10').status, 416);
  const playlist = { ...media, contentType: 'application/vnd.apple.mpegurl' };
  assert.equal(applyByteRange(playlist, 'bytes=0-1'), playlist);
});
test('rejects successful error documents, malformed ranges, and truncated bodies', async () => {
  for (const [status, body, headers] of [
    [200, Buffer.from('<html>gateway failed</html>'), {}],
    [200, Buffer.from('{"error":"missing"}'), {}],
    [200, ts, { 'content-length': '999' }],
    [206, ts, { 'content-range': 'bytes 0-1/999' }],
  ]) {
    let calls = 0;
    await assert.rejects(loadMedia('https://cdn.example/opaque', {}, {
      fetchResource: async () => { calls++; return response(status, body, headers); },
      sleep: async () => {},
    }));
    assert.equal(calls, 3);
  }
});
test('a truncated stream is discarded before retry and cancellation makes no requests', async () => {
  let calls = 0;
  const result = await loadMedia('https://cdn.example/opaque', {}, {
    fetchResource: async () => {
      if (++calls > 1) return response(200, ts);
      const broken = Readable.from((async function* () { yield Buffer.from('partial'); throw new Error('reset'); })());
      broken.statusCode = 200; broken.headers = {};
      return { response: broken, url: new URL('https://cdn.example/opaque') };
    },
    sleep: async () => {},
  });
  assert.deepEqual(result.body, ts);
  const controller = new AbortController(); controller.abort();
  await assert.rejects(loadMedia('https://cdn.example/opaque', {}, {
    signal: controller.signal,
    fetchResource: async () => { assert.fail('Cancelled request must not execute'); },
  }));
});
test('manifest sniffing supports extensionless paths and keeps binary keys intact', () => {
  const hls = '#EXTM3U\n#EXT-X-STREAM-INF:BANDWIDTH=770155\nopaque-child';
  assert.equal(mediaContentType(Buffer.from(hls), 'text/plain'), 'application/vnd.apple.mpegurl');
  const resources = [];
  rewritePlaylist(hls, 'https://cdn.example/master', (url, kind) => { resources.push({ url, kind }); return '/session/opaque'; });
  assert.equal(resources[0].kind, 'playlist');
  assert.equal(mediaContentType(Buffer.from([91, 0, 255, 12])), 'application/octet-stream');
  assert.throws(() => mediaContentType(Buffer.from('#EXTM3U\nnot-a-playlist')));
});
test('cache coalesces segment loads, bounds memory, expires, and isolates sessions', async () => {
  let clock = 0, calls = 0;
  const cache = new MediaCache({ maxBytes: 752, maxEntries: 2, ttl: 10, now: () => clock });
  const load = async () => { calls++; return { status: 200, body: ts, contentType: 'video/mp2t' }; };
  await Promise.all([cache.get('a:one:full', load), cache.get('a:one:full', load)]);
  assert.equal(calls, 1);
  await cache.get('b:one:full', load); assert.equal(calls, 2);
  await cache.get('a:two:full', load); assert.equal(cache.bytes, 752);
  assert.equal(cache.peek('a:one:full'), null);
  cache.removeSession('a'); assert.equal(cache.bytes, 376);
  clock = 11; assert.equal(cache.peek('b:one:full'), null); assert.equal(cache.bytes, 0);
});
test('prefetch reserves foreground capacity and cancelled sessions never populate cache', async () => {
  const cache = new MediaCache({ maxActive: 2, backgroundLimit: 1 });
  let complete;
  const controller = new AbortController();
  const first = cache.get('a:one:full', () => new Promise(resolve => { complete = resolve; }), { prefetch: true, signal: controller.signal });
  assert.equal(await cache.get('a:two:full', () => assert.fail(), { prefetch: true }), null);
  const foreground = await cache.get('b:one:full', async () => ({ status: 200, body: ts, contentType: 'video/mp2t' }));
  assert.equal(foreground.body, ts);
  controller.abort();
  complete({ status: 200, body: ts, contentType: 'video/mp2t' });
  await assert.rejects(first);
  assert.equal(cache.peek('a:one:full'), null);
  assert.equal(cache.inFlight.size, 0);
});
test('resolver serializes work, caps queue and caches by content', async () => {
  let active = 0, peak = 0, calls = 0;
  const queue = new ResolverQueue(async input => {
    calls++; active++; peak = Math.max(peak, active);
    await new Promise(resolve => setTimeout(resolve, 10)); active--;
    return { url: `https://cdn.test/${input.id}`, resolvedAt: Date.now() };
  }, { concurrency: 1 });
  const input = id => ({ provider: 'cinesrc', type: 'movie', id });
  const work = [queue.get(input(1)), queue.get(input(1)), queue.get(input(2))];
  await assert.rejects(queue.get(input(3)), { status: 429 });
  await Promise.all(work);
  assert.equal(peak, 1); assert.equal(calls, 2);
  await queue.get(input(2)); assert.equal(calls, 2);
});
test('resolver runs bounded parallel work and shares in-flight runs', async () => {
  let active = 0, peak = 0, calls = 0;
  const queue = new ResolverQueue(async input => {
    calls++; active++; peak = Math.max(peak, active);
    await new Promise(resolve => setTimeout(resolve, 20)); active--;
    return { url: `https://cdn.test/${input.id}`, resolvedAt: Date.now() };
  });
  const input = id => ({ provider: 'cinesrc', type: 'movie', id });
  await Promise.all([1, 1, 2, 3, 4].map(id => queue.get(input(id))));
  assert.equal(peak, 3); assert.equal(calls, 4);
});
test('HTTP contract enforces auth, premium, origin and provider', async () => {
  const auth = http.createServer((req, res) => {
    res.setHeader('Content-Type', 'application/json');
    if (req.headers.authorization === 'Bearer expired') { res.writeHead(401); res.end('{}'); return; }
    if (!req.url.startsWith('/auth/')) assert.equal(new URL(req.url, 'http://localhost').searchParams.get('user_id'), 'eq.test-user');
    res.end(req.url.startsWith('/auth/') ? '{"id":"test-user"}' : JSON.stringify([{ is_premium: req.headers.authorization === 'Bearer premium' }]));
  });
  auth.listen(0, '127.0.0.1'); await once(auth, 'listening');
  const child = fork(new URL('./server.mjs', import.meta.url), { env: { ...process.env, PORT: '0', SOCKET_PATH: '', SUPABASE_URL: `http://127.0.0.1:${auth.address().port}`, SUPABASE_ANON_KEY: 'test' }, stdio: ['ignore', 'ignore', 'inherit', 'ipc'] });
  try {
    const [message] = await once(child, 'message');
    const base = `http://127.0.0.1:${message.address.port}`;
    assert.equal((await fetch(`${base}/health`)).status, 200);
    const request = headers => fetch(`${base}/resolve`, { method: 'POST', headers: { 'Content-Type': 'application/json', ...headers }, body: JSON.stringify({ id: 1, type: 'movie', provider: 'vidsrc' }) });
    assert.equal((await request({})).status, 401);
    assert.equal((await request({ Authorization: 'Bearer expired' })).status, 401);
    assert.equal((await request({ Authorization: 'Bearer free' })).status, 403);
    assert.equal((await request({ Authorization: 'Bearer premium', Origin: 'https://evil.test' })).status, 403);
    assert.equal((await request({ Authorization: 'Bearer premium' })).status, 400);
    assert.equal((await fetch(`${base}/session/unknown/unknown`)).status, 410);
    const preflight = await fetch(`${base}/resolve`, { method: 'OPTIONS', headers: { Origin: 'https://veil-12353.web.app' } });
    assert.equal(preflight.status, 204);
    assert.equal(preflight.headers.get('access-control-allow-origin'), 'https://veil-12353.web.app');
    for (const origin of ['https://veil.is-live.dev', 'https://veil.vexellab.com']) {
      const response = await fetch(`${base}/resolve`, { method: 'OPTIONS', headers: { Origin: origin } });
      assert.equal(response.status, 204);
      assert.equal(response.headers.get('access-control-allow-origin'), origin);
    }
  } finally { child.kill(); auth.closeAllConnections(); await new Promise(resolve => auth.close(resolve)); }
});
