import http from 'node:http';
import { randomBytes } from 'node:crypto';
import { chmodSync } from 'node:fs';
import { pipeline } from 'node:stream/promises';
import { ResolverQueue, contentIdentity, warmBrowser } from './resolver.mjs';
import { readLimited, rewritePlaylist, upstream } from './network.mjs';
import { applyByteRange, loadMedia } from './media.mjs';
import { MediaCache } from './media-cache.mjs';

const base = process.env.PUBLIC_URL || 'https://api.vexellab.com/veil-player';
const supabase = process.env.SUPABASE_URL;
const anon = process.env.SUPABASE_ANON_KEY;
const origins = new Set((process.env.ALLOWED_ORIGINS || 'https://veil-12353.web.app,https://veil-12353.firebaseapp.com,https://veil.is-live.dev,https://veil.vexellab.com').split(',').map(origin => origin.trim()));
const queue = new ResolverQueue();
const sessions = new Map();
const rates = new Map();
const mediaCache = new MediaCache();
function closeSession(id, session) {
  session.controller.abort(); sessions.delete(id); mediaCache.removeSession(id);
}
const token = () => randomBytes(24).toString('base64url');
const expire = () => {
  const now = Date.now();
  for (const [id, session] of sessions) if (now - session.touched > 30 * 60000 || now - session.created > 6 * 3600000) closeSession(id, session);
  for (const [id, rate] of rates) if (now - rate.at > 60000) rates.delete(id);
};
setInterval(expire, 60000).unref();
function limited(id, max) {
  const now = Date.now();
  let rate = rates.get(id);
  if (!rate || now - rate.at > 60000) { rate = { at: now, count: 0 }; rates.set(id, rate); }
  return ++rate.count > max;
}
async function authenticate(req) {
  if (!supabase || !anon) throw Object.assign(new Error('Player service not configured'), { status: 503 });
  const authorization = req.headers.authorization;
  if (!authorization?.startsWith('Bearer ') || authorization.length > 8192) throw Object.assign(new Error('Please sign in again.'), { status: 401 });
  const headers = { apikey: anon, authorization };
  const response = await fetch(`${supabase}/auth/v1/user`, { headers, signal: AbortSignal.timeout(5000) });
  if (!response.ok) throw Object.assign(new Error('Please sign in again.'), { status: 401 });
  const user = await response.json();
  const profile = await fetch(`${supabase}/rest/v1/user_profiles?user_id=eq.${encodeURIComponent(user.id)}&select=is_premium`, { headers, signal: AbortSignal.timeout(5000) });
  if (!profile.ok || !(await profile.json())[0]?.is_premium) throw Object.assign(new Error('Premium playback required.'), { status: 403 });
  return user.id;
}
function register(session, url, kind = 'media') {
  const existing = session.reverse.get(url);
  if (existing) return `${base}/session/${session.id}/${existing}`;
  if (session.resources.size >= 5000) throw new Error('Playback resource limit');
  const id = token(); session.resources.set(id, { url, kind }); session.reverse.set(url, id);
  return `${base}/session/${session.id}/${id}`;
}
function sessionHeaders(session, target) {
  const headers = { ...session.headers };
  if (new URL(target).origin !== new URL(session.url).origin) { delete headers.cookie; delete headers.authorization; }
  return headers;
}
function prefetchResources(session, ids) {
  for (const id of ids) {
    const resource = session.resources.get(id);
    if (!resource || session.controller.signal.aborted) return;
    mediaCache.get(`${session.id}:${id}:full`, () => loadMedia(resource.url, sessionHeaders(session, resource.url), { signal: session.controller.signal }), { prefetch: true, signal: session.controller.signal }).catch(() => {});
  }
}
const server = http.createServer(async (req, res) => {
  const origin = req.headers.origin;
  if (origin && !origins.has(origin)) { res.writeHead(403); res.end(); return; }
  res.setHeader('Vary', 'Origin');
  if (origin) res.setHeader('Access-Control-Allow-Origin', origin);
  res.setHeader('Access-Control-Allow-Methods', 'GET, HEAD, POST, DELETE, OPTIONS');
  res.setHeader('Access-Control-Allow-Headers', 'authorization, content-type, range');
  res.setHeader('Access-Control-Expose-Headers', 'content-range, accept-ranges, content-length');
  res.setHeader('Cache-Control', 'no-store');
  res.setHeader('Referrer-Policy', 'no-referrer');
  const json = (status, data) => { res.writeHead(status, { 'Content-Type': 'application/json' }); res.end(JSON.stringify(data)); };
  try {
    if (req.method === 'OPTIONS') { res.writeHead(204); res.end(); return; }
    const path = new URL(req.url, 'http://localhost').pathname.replace(/^\/veil-player/, '');
    if (path === '/health' && req.method === 'GET') { json(200, { status: 'ok', provider: 'cinesrc', providers: ['cinesrc', 'vidrock'] }); return; }
    if (path === '/prewarm' && req.method === 'POST') {
      // Fire-and-forget: resolve ahead of play so /resolve hits the cache or joins the in-flight run.
      if (limited(`ip:${req.headers['x-real-ip'] || req.socket.remoteAddress}`, 20)) { json(429, { error: 'Too many requests.' }); return; }
      const user = await authenticate(req);
      if (limited(`prewarm:${user}`, 10)) { json(429, { error: 'Too many requests.' }); return; }
      const input = JSON.parse((await readLimited(req, 2048)).toString());
      try { contentIdentity(input); } catch { json(400, { error: 'Invalid title or unsupported player.' }); return; }
      queue.get(input).catch(() => {});
      json(202, { status: 'warming' }); return;
    }
    if (path === '/resolve' && req.method === 'POST') {
      const started = Date.now();
      expire();
      if (rates.size > 10000 || limited(`ip:${req.headers['x-real-ip'] || req.socket.remoteAddress}`, 20)) { json(429, { error: 'Too many requests. Please retry shortly.' }); return; }
      const user = await authenticate(req);
      const authenticated = Date.now();
      if (limited(`user:${user}`, 6)) { json(429, { error: 'Too many playback requests. Please retry shortly.' }); return; }
      const input = JSON.parse((await readLimited(req, 2048)).toString());
      try { contentIdentity(input); } catch { json(400, { error: 'Invalid title or unsupported player.' }); return; }
      if (sessions.size >= 30) { json(429, { error: 'Player busy. Please retry shortly.' }); return; }
      const source = await queue.get(input);
      const resolved = Date.now();
      if (res.destroyed) return;
      if (sessions.size >= 30) { json(429, { error: 'Player busy. Please retry shortly.' }); return; }
      const session = { ...source, id: token(), created: Date.now(), touched: Date.now(), resources: new Map(), reverse: new Map(), next: new Map(), controller: new AbortController(), active: 0 };
      sessions.set(session.id, session);
      console.info(JSON.stringify({ event: 'playback-resolve', provider: input.provider, authMs: authenticated - started, resolveMs: resolved - authenticated, totalMs: Date.now() - started }));
      json(200, { url: register(session, source.url, 'playlist'), provider: input.provider, format: 'hls' }); return;
    }
    const closing = /^\/session\/([\w-]+)$/.exec(path);
    if (closing && req.method === 'DELETE') {
      // Possession of the random session capability permits revoking it.
      const session = sessions.get(closing[1]);
      if (session) closeSession(closing[1], session);
      res.writeHead(204); res.end(); return;
    }
    const match = /^\/session\/([\w-]+)\/([\w-]+)$/.exec(path);
    if (match && ['GET', 'HEAD'].includes(req.method)) {
      expire();
      const session = sessions.get(match[1]);
      const resource = session?.resources.get(match[2]);
      const target = resource?.url;
      if (!target) { json(410, { error: 'Playback session expired. Please reopen the player.' }); return; }
      if (session.active >= 8) { json(429, { error: 'Too many media requests' }); return; }
      session.active++; session.touched = Date.now();
      try {
        const headers = sessionHeaders(session, target);
        const captured = resource.kind === 'playlist' && target === session.url &&
          session.playlist && Date.now() - session.playlistCapturedAt < 15000
          ? { status: 200, url: target, headers: {}, body: Buffer.from(session.playlist), contentType: 'application/vnd.apple.mpegurl' }
          : null;
        if (Date.now() - session.playlistCapturedAt >= 15000) session.playlist = null;
        if (req.headers.range) {
          if (!/^bytes=\d+-\d*$/.test(req.headers.range)) { json(400, { error: 'Invalid range' }); return; }
          headers.range = req.headers.range;
        }
        if (session.provider === 'vidrock') {
          const started = Date.now();
          try {
            // An HLS playlist is rewritten as a complete document. Ignore a
            // sniffing Range on it; keep exact byte ranges on media resources.
            if (resource.kind === 'playlist') delete headers.range;
            const fullKey = `${session.id}:${match[2]}:full`;
            const key = headers.range && !mediaCache.peek(fullKey) && !mediaCache.inFlight.has(fullKey)
              ? `${session.id}:${match[2]}:${headers.range}` : fullKey;
            const fetched = await mediaCache.get(key, () => captured || loadMedia(target, headers, { signal: session.controller.signal }), { signal: session.controller.signal });
            const media = applyByteRange(fetched, headers.range);
            console.info(JSON.stringify({ event: 'vidrock-media', kind: resource.kind, status: media.status, bytes: media.body.length, milliseconds: Date.now() - started, ranged: Boolean(headers.range), captured: Boolean(captured) }));
            if (res.destroyed) return;
            if (![200, 206].includes(media.status)) {
              if (media.headers['content-range']) res.setHeader('Content-Range', media.headers['content-range']);
              json(media.status, { error: 'Media source unavailable. Please retry playback.' }); return;
            }
            const playlist = media.contentType === 'application/vnd.apple.mpegurl';
            const body = playlist
              ? Buffer.from(rewritePlaylist(media.body.toString(), media.url, (link, kind) => register(session, link, kind)))
              : media.body;
            if (playlist && media.body.includes('#EXTINF:')) {
              const ids = media.body.toString().split('\n').map(s => s.trim()).filter(s => s && !s.startsWith('#'))
                .map(path => session.reverse.get(new URL(path, media.url).href));
              for (let i = 0; i < ids.length; i++) session.next.set(ids[i], ids.slice(i + 1, i + 4));
              if (req.method !== 'HEAD' && media.body.includes('#EXT-X-ENDLIST')) prefetchResources(session, ids.slice(0, 1));
            }
            const outgoing = { 'Content-Type': media.contentType, 'Content-Length': body.length };
            if (!playlist) {
              for (const key of ['content-range', 'accept-ranges']) if (media.headers[key]) outgoing[key] = media.headers[key];
            }
            res.writeHead(playlist ? 200 : media.status, outgoing);
            res.end(req.method === 'HEAD' ? undefined : body);
            if (!playlist && req.method !== 'HEAD') prefetchResources(session, session.next.get(match[2]) || []);
          } catch (error) {
            console.warn(JSON.stringify({ event: 'vidrock-media-failure', kind: resource.kind, milliseconds: Date.now() - started, cancelled: session.controller.signal.aborted, error: error.code || error.name }));
            throw error;
          }
          return;
        }
        if (captured) {
          const body = Buffer.from(rewritePlaylist(captured.body.toString(), captured.url, (link, kind) => register(session, link, kind)));
          res.writeHead(200, { 'Content-Type': captured.contentType, 'Content-Length': body.length });
          res.end(req.method === 'HEAD' ? undefined : body); return;
        }
        const { response, url } = await upstream(target, headers);
        if (response.statusCode >= 400) { const status = response.statusCode; response.destroy(); json(status, { error: 'Media source unavailable. Please retry playback.' }); return; }
        const playlist = /mpegurl/i.test(response.headers['content-type'] || '') || /\.m3u8(?:$|\?)/.test(url.href) || url.pathname.includes('/api/playlist/');
        if (req.method === 'HEAD') { res.writeHead(response.statusCode, { 'Content-Type': playlist ? 'application/vnd.apple.mpegurl' : 'application/octet-stream' }); response.destroy(); res.end(); return; }
        if (playlist) {
          const body = rewritePlaylist((await readLimited(response)).toString(), url, (link, kind) => register(session, link, kind));
          res.writeHead(200, { 'Content-Type': 'application/vnd.apple.mpegurl' }); res.end(body);
        } else {
          const outgoing = { 'Content-Type': 'application/octet-stream' };
          for (const key of ['content-range', 'accept-ranges', 'content-length']) if (response.headers[key]) outgoing[key] = response.headers[key];
          res.writeHead(response.statusCode, outgoing);
          await pipeline(response, res);
        }
      } finally { session.active--; }
      return;
    }
    json(404, { error: 'Not found' });
  } catch (error) {
    // Never log signed media URLs, cookies, access tokens or raw upstream errors.
    if (!res.headersSent && !res.destroyed) json(error.status || 502, { error: error.status ? error.message : 'Could not prepare playback. Please retry.' });
    else res.destroy();
  }
});
if (!process.env.SOCKET_PATH && process.env.PORT === '0') { /* tests: skip browser launch */ } else warmBrowser();
server.requestTimeout = 15000;
server.headersTimeout = 10000;
server.on('listening', () => process.send?.({ address: server.address() }));
if (process.env.SOCKET_PATH) {
  server.listen(process.env.SOCKET_PATH, () => chmodSync(process.env.SOCKET_PATH, 0o660));
} else {
  server.listen(Number(process.env.PORT || 8018), '127.0.0.1');
}
