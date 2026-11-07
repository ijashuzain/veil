import { resolve } from './resolver.mjs';
import { upstream, readLimited } from './network.mjs';
import { loadMedia } from './media.mjs';

const provider = process.argv[2] === 'vidrock' ? 'vidrock' : 'cinesrc';
const tv = process.argv.includes('tv');
const input = tv
  ? { provider, type: 'tv', id: provider === 'vidrock' ? 322430 : 1396, season: 1, episode: 1 }
  : { provider, type: 'movie', id: 157336 };
const source = await resolve(input);
console.log(JSON.stringify({ event: 'resolved', type: input.type, host: new URL(source.url).host }));
let target = source.url;
for (let depth = 0; depth < 3; depth++) {
  const headers = { ...source.headers };
  if (new URL(target).origin !== new URL(source.url).origin) { delete headers.cookie; delete headers.authorization; }
  if (provider === 'vidrock') {
    const media = await loadMedia(target, headers);
    console.log(JSON.stringify({ event: 'resource', depth, status: media.status, type: media.contentType, bytes: media.body.length }));
    if (media.status !== 200) throw new Error('Media check failed');
    if (media.contentType !== 'application/vnd.apple.mpegurl') break;
    const lines = media.body.toString().split('\n').map(s => s.trim());
    const entries = lines.filter(s => s && !s.startsWith('#'));
    if (lines.some(s => s.startsWith('#EXTINF:'))) {
      // Exercise an unbuffered seek destination rather than only the first chunk.
      let elapsed = 0, seek;
      for (let i = 0; i < lines.length; i++) {
        if (!lines[i].startsWith('#EXTINF:')) continue;
        const duration = Number.parseFloat(lines[i].slice(8));
        if (elapsed + duration > 45) { seek = new URL(lines[i + 1], media.url).href; break; }
        elapsed += duration;
      }
      if (!seek) throw new Error('Missing seek segment');
      const seekMedia = await loadMedia(seek, headers);
      console.log(JSON.stringify({ event: 'seek-segment', status: seekMedia.status, type: seekMedia.contentType, bytes: seekMedia.body.length }));
      if (seekMedia.status !== 200) throw new Error('Seek segment unavailable');
      const ranged = await loadMedia(seek, { ...headers, range: 'bytes=0-187' });
      console.log(JSON.stringify({ event: 'range', status: ranged.status, contentRange: ranged.headers['content-range'], bytes: ranged.body.length }));
      if (![200, 206].includes(ranged.status)) throw new Error('Range request failed');
    }
    target = new URL(entries[0], media.url).href;
    continue;
  }
  const { response, url } = await upstream(target, headers);
  console.log(JSON.stringify({ event: 'resource', depth, status: response.statusCode, host: url.host }));
  if (response.statusCode !== 200) { response.destroy(); process.exitCode = 1; break; }
  if (depth === 2) { response.destroy(); break; }
  const body = (await readLimited(response)).toString();
  if (!body.startsWith('#EXTM3U')) { process.exitCode = 1; break; }
  const next = body.split('\n').map(s => s.trim()).find(s => s && !s.startsWith('#'));
  if (!next) { process.exitCode = 1; break; }
  target = new URL(next, url).href;
}
