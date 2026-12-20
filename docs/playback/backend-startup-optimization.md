# Backend resolver/proxy startup optimization

Date: December 20, 2026.

## Scope

This follow-up targets the backend bottleneck clarified by the user, not the Flutter player. Changes are in the existing Node backend. No Rust dependency, API contract change, production deployment, or service restart is included.

## Avoidable work removed

1. **Repeated TCP/TLS connections.** `network.mjs` previously passed `agent: false` to every upstream HTTPS request. It now uses a keep-alive agent with at most 32 sockets per origin/address pool, 64 overall, four idle sockets per pool, and a 15-second socket timeout. The pool key includes the validated IP address in addition to Node's HTTPS origin/TLS key. Each request and redirect still validates all resolved addresses and pins new connections to the selected validated address. Cookies/authorization are still stripped on cross-origin redirects. There is no new DNS-validation cache or authentication cache.
2. **Refetching the playlist already captured by Chromium.** The resolver now retains the selected master or completed VOD playlist when its UTF-8 body is at most 256 KiB. Its timestamp records when capture completed, not when a later cache hit occurs. The session can rewrite and serve that document for up to 15 seconds from capture, avoiding another upstream fetch, including an immediate native preflight and player load. Live media playlists are excluded, expired captures fall back to the original network path, and the existing two-minute source URL cache does not refresh the captured-body timestamp. The original master document is kept intact, including alternate audio declarations.
3. **Starting first-segment prefetch too late.** VidRock previously prefetched only the next segments after serving a full media segment. It now also starts fetching the first segment when a completed VOD media playlist is prepared. Existing session-scoped cache keys, request coalescing, capacity limits, abort signals, and media validation remain in use. HEAD and live-media playlist responses do not trigger this new prefetch. The next-three-segment behavior remains unchanged.
4. **Insufficient phase visibility.** Successful resolves log provider, authentication time, resolution time, and total time. VidRock media logs also say whether the initial playlist was served from capture. Logs do not contain signed URLs, user IDs, cookies, bearer tokens, or playlist content. Resolve time currently includes request-body parsing and queue wait as well as provider resolution.

The selected provider, authorization/premium checks, redirect checks, retry limits, response-size limits, and awaited browser-context closure remain unchanged. Complete-segment buffering for VidRock is deliberately retained: the current retry logic must not splice a truncated attempt into a new response. Streaming that path requires a separate design rather than simply removing the buffer.

## Limited transport measurement

Manual profiling used the actual old and new `upstream` implementations against the same read-only production health URL, without credentials. The response was only 70 bytes. The old implementation was loaded from committed Git source before the pooling change was committed.

| Transport | Sequential requests from this machine | Socket reuse |
| --- | --- | --- |
| Old `agent: false` | 895 ms, 860 ms, 811 ms | false on all three |
| New keep-alive agent | 801 ms cold, then 252 ms, 252 ms, 272 ms | false first, true on the next three |

Every request returned HTTP 200. This shows functioning connection reuse and lower warm-request latency in this small sample. It is **not** a measurement of a movie's startup time, CDN bandwidth, production proxy throughput, authenticated resolution, or CPU consumption. Request order, route, DNS answers, and remote conditions affect timings. No guaranteed movie speedup or statistically significant performance claim follows from this sample.

## Rust decision

Rust can replace this backend, preserving the existing `/resolve` and `/session` contract so the client need not change. That would require backend build/deployment changes. But a Rust process that still disables pooling, refetches an already captured playlist, waits for the same provider page, and buffers the same segments would keep those costs.

The smallest useful step is to ship the corrected request lifecycle and measure phase timings. A later Rust HTTP/cache layer is justified if profiling identifies significant CPU, memory, or scheduling pressure in the proxy after network costs are separated. Current measurements establish connection setup cost, not a Node CPU bottleneck. Browser-driven provider resolution still needs a browser or a supported replacement API regardless of the orchestration language.

## Validation and deployment boundary

- Existing pinned backend dependencies installed with `npm ci --ignore-scripts --no-audit --no-fund`. No dependency or lockfile change was needed.
- `node --check` passes for changed resolver, transport, and server modules. `git diff --check` passes.
- Manual read-only transport profiling exercised both network implementations, including actual reused sockets.
- No unit, integration, or e2e tests were written or run, in accordance with the global test policy.
- Captured-playlist serving, prefetch, real provider resolution, long playback, authenticated premium access, and concurrent-user behavior have not been exercised end to end with these backend changes.
- These are local committed changes only. Production remains unchanged until a reviewed backend deployment and restart. In-memory sessions are lost when this service restarts, so deployment needs to account for active viewers.

## Primary references

- Node HTTP Agent connection reuse, pool keys and limits: https://nodejs.org/api/http.html
- Node HTTPS Agent behavior and TLS configuration: https://nodejs.org/api/https.html
- Apple HLS alternate media and master playlist declarations: https://developer.apple.com/documentation/http-live-streaming/adding-alternate-media-to-a-playlist
- Rust asynchronous HTTP client and connection reuse: https://docs.rs/reqwest/latest/reqwest/

Platform facts above are supported by the primary documentation. VEIL-specific findings and timings come from inspection and the manual profiling described here, not external benchmarks.

## Deployed 2026-12-20 20:41 UTC

Deployed `network.mjs`, `server.mjs` and `resolver.mjs` (HEAD) to `/opt/veil-player` and restarted `veil-player.service`. Production previously matched the pre-optimization commit exactly. Backup: `/opt/veil-player-backup-20261220`. `node --check` passed. The service is active, and local plus public `/veil-player/health` return ok. Rollback: copy backup files back and restart.
