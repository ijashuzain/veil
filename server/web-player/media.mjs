import { setTimeout as delay } from 'node:timers/promises';
import { upstream, readLimited } from './network.mjs';

const transientStatuses = new Set([408, 429, 500, 502, 503, 504]);
const maxBytes = 8 * 1024 * 1024;

export function mediaContentType(body, declared = '') {
  if (!body.length) throw new Error('Empty media response');
  const prefix = body.subarray(0, 512).toString('utf8').trimStart();
  if (prefix.startsWith('#EXTM3U')) {
    const text = body.toString('utf8');
    if (!/#EXT(?:INF|-X-STREAM-INF|-X-MEDIA):/.test(text)) throw new Error('Invalid HLS response');
    return 'application/vnd.apple.mpegurl';
  }
  let jsonDocument = false;
  if (/^[\[{]/.test(prefix)) {
    try { JSON.parse(body.toString('utf8')); jsonDocument = true; } catch { /* Binary keys/segments may start with these bytes. */ }
  }
  if (/mpegurl|application\/json/i.test(declared) || jsonDocument || /^(?:<!doctype|<html|<head|<body|<\?xml|bad gateway|access denied|not found|upstream error)/i.test(prefix)) {
    throw new Error('Upstream returned an error document');
  }
  // VidRock labels MPEG-TS bytes as text/html. Sniff bytes, not that MIME.
  if (body.length >= 188 && body[0] === 0x47 && (body.length < 376 || body[188] === 0x47)) return 'video/mp2t';
  if (/^(ftyp|styp|moof|moov|sidx|emsg)$/.test(body.subarray(4, 8).toString('ascii'))) return 'video/mp4';
  if (prefix.startsWith('WEBVTT')) return 'text/vtt';
  return 'application/octet-stream';
}

// Buffer before replying: a truncated attempt must never be spliced into its retry.
export async function loadMedia(raw, headers, {
  signal,
  fetchResource = (url, requestHeaders, attemptSignal) => upstream(url, requestHeaders, 0, new URL(url).origin, attemptSignal),
  sleep = delay,
} = {}) {
  for (let attempt = 0; attempt < 3; attempt++) {
    signal?.throwIfAborted();
    const deadline = AbortSignal.timeout(15000);
    const attemptSignal = signal ? AbortSignal.any([signal, deadline]) : deadline;
    let response;
    try {
      const result = await fetchResource(raw, headers, attemptSignal);
      response = result.response;
      const status = response.statusCode;
      if (transientStatuses.has(status)) {
        response.destroy();
        throw new Error('Transient upstream failure');
      }
      if (![200, 206].includes(status)) {
        response.destroy();
        return { status, url: result.url, headers: {}, body: Buffer.alloc(0) };
      }
      const body = await readLimited(response, maxBytes);
      attemptSignal.throwIfAborted();
      if (response.headers['content-length'] != null && Number(response.headers['content-length']) !== body.length) throw new Error('Truncated media response');
      if (status === 206) {
        const range = /^bytes (\d+)-(\d+)\/(\d+|\*)$/.exec(response.headers['content-range'] || '');
        if (!range || Number(range[2]) - Number(range[1]) + 1 !== body.length) throw new Error('Invalid byte range response');
      }
      const contentType = mediaContentType(body, response.headers['content-type']);
      return { status, url: result.url, headers: response.headers, body, contentType };
    } catch (error) {
      response?.destroy();
      signal?.throwIfAborted();
      if (attempt === 2) throw error;
      await sleep(attempt === 0 ? 250 : 750, undefined, { signal });
    }
  }
}

// Some VidRock workers ignore Range and return the entire segment with 200.
// Translate that validated body into the exact byte range requested by AVPlayer.
export function applyByteRange(media, range) {
  if (!range || media.status !== 200 || media.contentType === 'application/vnd.apple.mpegurl') return media;
  const match = /^bytes=(\d+)-(\d*)$/.exec(range);
  if (!match) throw new Error('Invalid range');
  const start = Number(match[1]);
  const end = match[2] ? Math.min(Number(match[2]), media.body.length - 1) : media.body.length - 1;
  if (!Number.isSafeInteger(start) || !Number.isSafeInteger(end) || start > end) {
    return { ...media, status: 416, headers: { 'content-range': `bytes */${media.body.length}` }, body: Buffer.alloc(0) };
  }
  return {
    ...media, status: 206,
    headers: { ...media.headers, 'accept-ranges': 'bytes', 'content-range': `bytes ${start}-${end}/${media.body.length}` },
    body: media.body.subarray(start, end + 1),
  };
}
