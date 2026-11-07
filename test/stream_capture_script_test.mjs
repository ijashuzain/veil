import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import vm from 'node:vm';
import { test } from 'node:test';

const source = readFileSync(new URL('../lib/src/features/native_player/utils/stream_capture_script.dart', import.meta.url), 'utf8').split("r'''")[1].split("''';")[0];
const playlist = '#EXTM3U\n#EXT-X-STREAM-INF:BANDWIDTH=770155\nhttps://cdn.example/variant';
const url = 'https://cdn.example/signed-extensionless';

function harness({ body = playlist, mime = 'application/vnd.apple.mpegurl', video = null, requireMaster = false, captureMedia = false } = {}) {
  const captures = [];
  let inspect;
  class XHR {
    open() {}
    setRequestHeader() {}
    addEventListener(name, callback) { this[name] = callback; }
    getResponseHeader() { return mime; }
  }
  const window = {
    __veilRequireHlsMaster: requireMaster,
    __veilCaptureNativeMedia: captureMedia,
    fetch: async () => new Response(body, { headers: { 'content-type': mime } }),
    addEventListener() {},
    flutter_inappwebview: { callHandler: (name, data) => captures.push({ name, data }) },
  };
  const context = {
    window, XMLHttpRequest: XHR, URL, Headers, TextDecoder,
    location: new URL('https://vidrock.net/tv/322430/1/1'),
    navigator: { userAgent: 'test-agent' },
    document: {
      addEventListener() {}, getElementById() { return null; },
      querySelector() { return null; },
      querySelectorAll(selector) { return selector === 'video' && video ? [video] : []; },
    },
    setInterval(fn) { inspect = fn; },
  };
  vm.runInNewContext(source, context);
  return { window, XHR, captures, inspect };
}

test('fetch captures extensionless HLS by MIME and preserves request headers', async () => {
  const h = harness();
  await h.window.fetch(url, { headers: { 'X-Playback': 'fixture' } });
  await new Promise(resolve => setTimeout(resolve, 20));
  assert.equal(h.captures.length, 1);
  assert.equal(h.captures[0].data.url, url);
  assert.equal(h.captures[0].data.playlist, playlist);
  assert.equal(h.captures[0].data.headers['x-playback'], 'fixture');
});

test('VixSrc ignores child playlists but captures the master with audio groups intact', async () => {
  const master = '#EXTM3U\n#EXT-X-MEDIA:TYPE=AUDIO,GROUP-ID="audio",NAME="Italian",LANGUAGE="ita",URI="ita.m3u8"\n#EXT-X-MEDIA:TYPE=AUDIO,GROUP-ID="audio",NAME="English",LANGUAGE="eng",URI="eng.m3u8"\n#EXT-X-STREAM-INF:BANDWIDTH=1000000,AUDIO="audio"\nvideo.m3u8';
  for (const [body, count] of [['#EXTM3U\n#EXTINF:5\nsegment.ts', 0], [master, 1]]) {
    const h = harness({ body, requireMaster: true, mime: 'text/plain' });
    await h.window.fetch('https://vixsrc.to/playlist/123?token=fixture');
    await new Promise(resolve => setTimeout(resolve, 20));
    assert.equal(h.captures.length, count);
    if (count) assert.equal(h.captures[0].data.playlist, master);
  }
});

test('VixSrc native HLS capture supports extensionless URLs and stays muted', () => {
  const video = { currentSrc: url, play: () => Promise.resolve() };
  const h = harness({ video, requireMaster: true });
  h.inspect();
  assert.equal(video.muted, true);
  assert.equal(h.captures[0].data.direct, true);
});

test('regional native capture offers MP4 for bounded validation and never emits blob URLs', () => {
  for (const [src, expected] of [['https://cdn.example/video.mp4', 1], ['blob:https://vidnest.fun/123', 0]]) {
    const video = { currentSrc: src, play: () => Promise.resolve() };
    const h = harness({ video, captureMedia: true });
    h.inspect();
    h.inspect();
    assert.equal(video.muted, true);
    assert.equal(h.captures.length, expected);
    if (expected) assert.equal(h.captures[0].data.direct, true);
  }
});

test('XHR captures binary HLS but rejects HTML and binary segments', () => {
  for (const [body, mime, expected] of [
    [playlist, 'application/vnd.apple.mpegurl', 1],
    ['<html>Unavailable</html>', 'application/vnd.apple.mpegurl', 0],
    [playlist, 'video/mp2t', 0],
  ]) {
    const h = harness({ mime });
    const xhr = new h.XHR();
    xhr.open('GET', url);
    xhr.status = 200;
    xhr.responseURL = url;
    xhr.responseType = 'arraybuffer';
    xhr.response = new TextEncoder().encode(body).buffer;
    xhr.load();
    assert.equal(h.captures.length, expected);
  }
});

test('native video extensionless URL is offered for validation, not demo MP4/blob', () => {
  for (const [src, expected] of [[url, 1], ['https://vidrock.net/demo-video.mp4', 0], ['blob:https://vidrock.net/id', 0]]) {
    const h = harness({ video: { currentSrc: src } });
    h.inspect();
    h.inspect();
    assert.equal(h.captures.length, expected);
    if (expected) assert.equal(h.captures[0].data.direct, true);
  }
});
