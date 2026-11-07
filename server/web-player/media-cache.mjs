// Shared capacity, but keys include opaque playback session IDs: credentials and
// bytes are never reused across users. Only validated complete media is cached.
export class MediaCache {
  constructor({ maxBytes = 24 * 1024 * 1024, maxEntries = 96, ttl = 60000, maxActive = 8, backgroundLimit = 4, now = Date.now } = {}) {
    Object.assign(this, { maxBytes, maxEntries, ttl, maxActive, backgroundLimit, now });
    this.entries = new Map(); this.inFlight = new Map(); this.bytes = 0;
  }
  peek(key) {
    const item = this.entries.get(key);
    if (!item) return null;
    if (this.now() - item.at >= this.ttl) { this.remove(key); return null; }
    this.entries.delete(key); this.entries.set(key, item);
    return item.media;
  }
  remove(key) {
    const item = this.entries.get(key);
    if (item) { this.bytes -= item.media.body.length; this.entries.delete(key); }
  }
  removeSession(id) {
    for (const key of this.entries.keys()) if (key.startsWith(`${id}:`)) this.remove(key);
  }
  async get(key, loader, { prefetch = false, signal } = {}) {
    signal?.throwIfAborted();
    const cached = this.peek(key);
    if (cached) return cached;
    if (this.inFlight.has(key)) return this.inFlight.get(key);
    if (prefetch && this.inFlight.size >= this.backgroundLimit) return null;
    if (this.inFlight.size >= this.maxActive) throw Object.assign(new Error('Media service busy. Please retry.'), { status: 429 });
    const work = Promise.resolve().then(loader).then(media => {
      signal?.throwIfAborted();
      if (media.status === 200 && media.contentType !== 'application/vnd.apple.mpegurl' && media.body.length <= this.maxBytes) {
        this.remove(key);
        while (this.entries.size && (this.bytes + media.body.length > this.maxBytes || this.entries.size >= this.maxEntries)) this.remove(this.entries.keys().next().value);
        this.entries.set(key, { media, at: this.now() }); this.bytes += media.body.length;
      }
      return media;
    }).finally(() => this.inFlight.delete(key));
    this.inFlight.set(key, work);
    return work;
  }
}
