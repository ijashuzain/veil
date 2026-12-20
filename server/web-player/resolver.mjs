import { chromium } from 'playwright';
import { publicTarget } from './network.mjs';

export function contentIdentity(input) {
  if (!input || !Number.isSafeInteger(input.id) || input.id <= 0 || !['movie', 'tv'].includes(input.type) || !['cinesrc', 'vidrock'].includes(input.provider)) throw new Error('Invalid title or provider');
  if (input.type === 'tv' && (![input.season, input.episode].every(n => Number.isSafeInteger(n) && n > 0 && n < 10000))) throw new Error('Invalid episode');
  return `${input.provider}:${input.type}:${input.id}:${input.type === 'tv' ? `${input.season}:${input.episode}` : ''}`;
}

export function providerEntry(input) {
  contentIdentity(input);
  if (input.provider === 'vidrock') return new URL(`https://vidrock.net/${input.type}/${input.id}${input.type === 'tv' ? `/${input.season}/${input.episode}` : ''}`);
  const entry = new URL(`https://cinesrc.st/embed/${input.type}/${input.id}`);
  if (input.type === 'tv') { entry.searchParams.set('s', input.season); entry.searchParams.set('e', input.episode); }
  return entry;
}

const LAUNCH_ARGS = ['--disable-dev-shm-usage', '--autoplay-policy=no-user-gesture-required', '--disable-gpu', '--disable-extensions', '--disable-background-networking', '--disable-sync', '--no-first-run', '--mute-audio', '--blink-settings=imagesEnabled=false'];
const BLOCKED_TYPES = new Set(['image', 'font', 'stylesheet', 'media', 'texttrack', 'manifest', 'other']);
const BLOCKED_HOSTS = /(?:^|\.)(?:google-analytics|googletagmanager|doubleclick|googlesyndication|adservice|facebook|hotjar|clarity|histats|popads|propeller|adsterra|onclickads|cloudflareinsights)\./i;
let browserPromise = null;
function sharedBrowser() {
  if (!browserPromise) {
    browserPromise = chromium.launch({ headless: true, chromiumSandbox: true, timeout: 15000, args: LAUNCH_ARGS }).then(browser => {
      browser.on('disconnected', () => { browserPromise = null; });
      return browser;
    }, error => { browserPromise = null; throw error; });
  }
  return browserPromise;
}
/** Launch Chromium ahead of the first request so no user pays for the cold start. */
export function warmBrowser() { return sharedBrowser().then(() => true, () => false); }

// Hostname -> validated address. Avoids a DNS round trip per origin on every resolve.
const targetCache = new Map();
function cachedTarget(url) {
  const hit = targetCache.get(url.origin);
  if (hit && Date.now() - hit.at < 60000) return hit.value;
  const value = publicTarget(url.href);
  value.catch(() => targetCache.delete(url.origin));
  targetCache.set(url.origin, { at: Date.now(), value });
  if (targetCache.size > 200) targetCache.delete(targetCache.keys().next().value);
  return value;
}

export async function resolve(input) {
  const entry = providerEntry(input);
  const vidrock = input.provider === 'vidrock';
  const browser = await sharedBrowser();
  const context = await browser.newContext({ viewport: { width: 1280, height: 720 }, serviceWorkers: 'block' });
  const hardDeadline = setTimeout(() => context.close().catch(() => {}), vidrock ? 85000 : 45000);
  try {
    await context.addInitScript(() => {
      window.open = () => null;
      document.addEventListener('play', event => { if (event.target.tagName === 'VIDEO') event.target.muted = true; }, true);
    });
    await context.route('**/*', async route => {
      try {
        const request = route.request();
        const url = new URL(request.url());
        if (!['https:', 'http:'].includes(url.protocol)) return route.continue();
        if (url.protocol !== 'https:') return route.abort();
        if (BLOCKED_HOSTS.test(url.hostname) || (BLOCKED_TYPES.has(request.resourceType()) && !/\.m3u8(?:[?#]|$)|\/api\/playlist\//i.test(url.href))) return route.abort();
        await cachedTarget(url);
        await route.continue();
      } catch { await route.abort().catch(() => {}); }
    });
    const page = await context.newPage();
    context.on('page', popup => { if (popup !== page) popup.close().catch(() => {}); });
    const candidates = new Map();
    let wake = () => {};
    page.on('response', response => {
      if (!response.ok() || (!/mpegurl/i.test(response.headers()['content-type'] || '') && !/\.m3u8(?:[?#]|$)|\/api\/playlist\//i.test(response.url()))) return;
      (async () => {
        const body = await response.text();
        const capturedAt = Date.now();
        if (body.length <= 4 * 1024 * 1024 && body.trimStart().startsWith('#EXTM3U')) {
          candidates.set(response.url(), { body, capturedAt, headers: await response.request().allHeaders() });
          wake();
        }
      })().catch(() => {});
    });
    // Do not await the load: the playlist request usually fires long before `domcontentloaded`.
    const navigation = page.goto(entry.href, { waitUntil: 'commit', timeout: 20000 }).catch(error => error);
    const deadline = Date.now() + (vidrock ? 55000 : 30000);
    const hasMaster = () => [...candidates.values()].some(c => c.body.includes('#EXT-X-STREAM-INF'));
    let firstSeen = 0;
    while (Date.now() < deadline) {
      if (candidates.size) {
        firstSeen ||= Date.now();
        // Prefer a master playlist but never wait more than 400ms for one.
        if (hasMaster() || Date.now() - firstSeen > 400) break;
      }
      for (const frame of page.frames()) {
        frame.evaluate(() => {
          document.querySelectorAll('video').forEach(v => { v.muted = true; v.play().catch(() => {}); });
          const play = document.querySelector('#bigPlay, .jw-icon-display, .vjs-big-play-button, button[aria-label="Play"]');
          if (play && !play.dataset.veilClicked) { play.dataset.veilClicked = '1'; play.click(); }
        }).catch(() => {});
      }
      await new Promise(resolve => { wake = resolve; setTimeout(resolve, 150); });
    }
    const selected = [...candidates].find(([, c]) => c.body.includes('#EXT-X-STREAM-INF')) ?? [...candidates][0];
    if (!selected) { const failed = await Promise.race([navigation, Promise.resolve(null)]); throw new Error(failed instanceof Error ? 'Provider page failed to load' : 'No playable stream resolved'); }
    const [url, capture] = selected;
    const headers = {};
    for (const name of ['referer', 'origin', 'user-agent', 'authorization', 'cookie']) if (capture.headers[name]) headers[name] = capture.headers[name];
    if (vidrock) {
      headers.origin = entry.origin;
      headers.referer = `${entry.origin}/`;
    }
    const cookies = await context.cookies(url);
    if (cookies.length) headers.cookie = cookies.map(c => `${c.name}=${c.value}`).join('; ');
    // Retain only bounded master/VOD documents, never a changing live media playlist.
    const playlist = Buffer.byteLength(capture.body, 'utf8') <= 256 * 1024
      && /(?:^|\n)#EXT-X-(?:STREAM-INF:|ENDLIST(?:\r?\n|$))/.test(capture.body)
      ? capture.body : null;
    return { url, headers, provider: input.provider, resolvedAt: Date.now(), playlist, playlistCapturedAt: playlist === null ? null : capture.capturedAt };
  } finally {
    clearTimeout(hardDeadline);
    // Keep browser activity stopped before handing credentials and playlist to a session.
    await context.close().catch(() => {});
  }
}

const CACHE_MS = 2 * 60000;
const CONCURRENCY = 3;
export class ResolverQueue {
  constructor(worker = resolve, { concurrency = CONCURRENCY, cacheMs = CACHE_MS } = {}) {
    this.worker = worker; this.concurrency = concurrency; this.cacheMs = cacheMs;
    this.waiting = 0; this.running = 0; this.pending = []; this.cache = new Map(); this.inflight = new Map();
  }
  fresh(key) {
    const cached = this.cache.get(key);
    return cached && Date.now() - cached.resolvedAt < this.cacheMs ? cached : null;
  }
  acquire() {
    if (this.running < this.concurrency) { this.running++; return Promise.resolve(); }
    return new Promise(resolve => this.pending.push(resolve));
  }
  release() {
    const next = this.pending.shift();
    if (next) next(); else this.running--;
  }
  async get(input) {
    const key = contentIdentity(input);
    const cached = this.fresh(key);
    if (cached) return cached;
    // Identical concurrent requests (prewarm + play) share one browser run.
    const shared = this.inflight.get(key);
    if (shared) return shared;
    if (this.waiting >= this.concurrency * 2) throw Object.assign(new Error('Player busy. Please retry shortly.'), { status: 429 });
    this.waiting++;
    const result = (async () => {
      await this.acquire();
      try {
        const value = await this.worker(input);
        this.cache.set(key, value);
        if (this.cache.size > 30) this.cache.delete(this.cache.keys().next().value);
        return value;
      } finally { this.release(); }
    })();
    this.inflight.set(key, result);
    try { return await result; } finally { this.waiting--; this.inflight.delete(key); }
  }
}
