# VEIL audio tracks, startup latency, and Rust

Investigation date: December 20, 2026.

## Recommendation

Keep Flutter UI, Android Media3/ExoPlayer, and Apple AVPlayer. Fix playlist capture and native track discovery first. Rust can own a shared HTTP/parser/cache layer later, but rewriting the whole pipeline is not justified by the evidence available in this checkout. No before/after playback benchmark or reproduction of the exact Ramayana release has been completed.

## Observed architecture

- `NativePlayerView._start` resolves one explicitly selected provider, closes the resolver browser, initializes the native controller, restores volume/position, then plays. Provider switching is not automatic.
- Most mobile providers use `CineSrcStreamResolver` with a headless WebView executing the provider page. Mobile VidRock and web CineSrc use `WebStreamResolver` and the authenticated backend.
- `server/web-player/resolver.mjs` already reuses Chromium, deduplicates simultaneous prewarm/play requests, caches resolved sources for two minutes, limits concurrency, and briefly prefers a master over a child playlist.
- `preferredNativeHlsUrl` already preserves masters containing `EXT-X-MEDIA`. Changing that function alone would not fix a capture that started from a child playlist.
- Audio UI uses actual native track IDs, not manifest language labels. This is correct because player track IDs and playlist labels are different namespaces.
- The detail sheet currently prewarms remote CineSrc for movies. Most native providers resolve locally, so this does not make all mobile server choices warm.
- Existing diagnostics separate resolved, nativeReady, and nativePlaying events, but are debug-only. The playing diagnostic is emitted after the playhead reaches three seconds, so it is not an exact first-frame measurement.

## Verified defects addressed in capture

1. Most providers accepted the first valid playlist immediately. A child can arrive before a master and omit alternate audio groups. Give a child a bounded 400 ms grace period, accepting a valid master immediately. Recheck cancellation and completion after the asynchronous wait.
2. Direct `<video>` URL inspection and fetch/XHR body capture shared one deduplication set. Merely inspecting a URL could suppress the later actual playlist body, even if the direct Dart probe failed. Separate direct inspection from body deduplication.
3. Resolver URLs explicitly requested `autoplay=false`. Request muted autoplay instead to avoid waiting for a provider play gate before it requests media. Providers can ignore this parameter, so this is an opportunity to remove a gate, not a guaranteed timing reduction. Browser teardown before native playback remains unchanged.

The 400 ms grace is deliberately bounded. It does not reconstruct an undisclosed master, recover languages absent from the source, or guarantee a master that arrives later. VixSrc still explicitly requires a master. A blanket master requirement for every provider would break legitimate media-playlist-only sources.

## Native audio fixes

- Android no longer offers tracks reported unsupported by the current decoder. Selection validates the original 64-bit index before narrowing it, rejects unsupported tracks, and explicitly re-enables the audio track type.
- Android's Dart adapter now waits for the requested audio track ID rather than treating any audio-change event as completion. A local completer and identity-checked cleanup prevent an older selection from clearing a newer pending operation.
- Apple enumeration omits unplayable media options while preserving their original selection indices and prefers the extended language tag when available. Missing player items and invalid/unplayable selection IDs return explicit Flutter errors rather than assertions or silent no-ops.
- These are platform correctness fixes, not proof that the particular Ramayana source contains additional languages. Apple discovery still uses the existing synchronous Pigeon API, so this patch does not claim to eliminate every possible metadata-readiness issue.

## Where startup time goes

| Stage | What can delay it | Appropriate remedy |
| --- | --- | --- |
| Provider resolution | Page scripts, upstream availability, play gates, cold WebView/Chromium | Muted autoplay, reuse existing backend browser/cache, measure the chosen provider |
| Session/proxy setup | Authentication, premium lookup, upstream playlist requests | Preserve authorization, avoid duplicate work only after tracing it |
| First media bytes | CDN RTT, segment size, proxy retries, origin throughput | Reuse connections, bounded prefetch, review slow resource timings |
| Player preparation | Manifest/codec discovery, audio selection metadata | Correct async discovery and avoid synchronous metadata assumptions |
| Buffer/seek | Required initial buffer and distant resume seek | Tune conservatively on hardware, keep rebuffer protection |

The VidRock Dart path additionally fetches its playlist before creating the controller, with a 50-second request timeout. The backend can retry media requests, and its media response handling can buffer a complete response. These are potential sources of delay, not measured causes of this report. Removing validation, reducing every timeout, or streaming unvalidated error bodies would not be a safe speed fix.

The old deployment notes report a roughly 30-second VidRock seek on a different title in October. That is historical evidence only, not a measurement of Ramayana or the current service.

## Can the whole pipeline use Rust?

| Layer | Technically possible? | Value for VEIL |
| --- | --- | --- |
| HTTP fetching | Yes, e.g. asynchronous `reqwest` with a reused client | Useful if profiling shows connection/cache/backpressure problems, not inherently faster Internet |
| Playlist parsing and source orchestration | Yes, via a C ABI exposed to Dart FFI | Reasonable shared core if duplication becomes material |
| Provider page execution | Rust can orchestrate a browser, but an HTTP client does not execute a provider's JavaScript page | Existing WebView/Chromium remains necessary for the current integration unless a supported API replaces it |
| Playback orchestration | Yes, Rust can call native APIs through bindings | Adds a bridge without removing AVPlayer/Media3 responsibilities |
| Full media engine | Rust bindings to GStreamer exist | Adds runtime/plugins, packaging and hardware-output integration work. Not a small language swap |
| Flutter web | Requires a separate browser/Wasm integration | Native `dart:ffi` is not the browser playback solution |

Rust HTTP clients support async I/O and pooling. That does not eliminate CDN latency, provider scripting, signed-session setup, or buffering. GStreamer's Rust bindings still require the native GStreamer runtime and appropriate plugins. A media-engine replacement would need explicit verification of hardware decode, supported codecs, A/V sync, audio routes, background/interruption behavior, subtitles, seeking, texture rendering, accessibility, lifecycle and platform packaging. Do not assume feature parity.

If a Rust component becomes warranted, expose a narrow asynchronous interface for resolving a source and returning URL, headers, expiry and metadata. Keep credentials out of logs, retain cancellation/timeouts, and leave actual playback on the existing native engines. Do not route every video frame or segment through Dart FFI. No Rust dependency or prototype is added in this fix.

## Checks completed

- `flutter pub get` restored the missing local package configuration without tracked dependency changes.
- Focused `flutter analyze --no-pub` across the native player feature and changed Android Dart adapter passed with no issues.
- Extracted capture JavaScript passed `node --check`. Changed capture Dart files passed the formatting check. `git diff --check` passed.
- `flutter build ios --simulator --debug --no-pub` passed and produced `build/ios/iphonesimulator/Runner.app`. Regenerating Flutter build configuration and running pod install resolved the initial direct-Xcode missing-module/stale-path failure. This is compilation, not a playback acceptance run. **Release-preflight correction:** the app's package configuration resolves hosted `video_player_android` and `video_player_avfoundation` packages, not the vendored `packages/` files containing the native fixes. This build therefore did not compile or validate those vendored native edits. They must be explicitly wired into a new native store build, not described as already included in the app or an OTA patch.
- Android native compilation was attempted but blocked by a Gradle 8.14 distribution download timeout. Android Java changes remain uncompiled in this session.
- Repaired a missing `VideoPlayerPlatform` import in the user's existing untracked `volume_boost.dart`. Existing volume work remains uncommitted, separate from the audio/startup commits.

## Acceptance work still needed

No simulator was booted during the initial runtime availability check. A physical iPhone was subsequently detected but was not modified or used for playback. The exact Ramayana identity, selected player and upstream audio availability were not established. Static analysis cannot prove that a provider currently serves multiple languages.

The exact failing source cannot be identified from this checkout: a repository-wide search found no Ramayana identity or playback record. A read-only production `/veil-player/health` request returned HTTP 200 with CineSrc and VidRock advertised, but that proves only service health, not authenticated resolution or media availability. The local workspace does not resolve an installed `playwright` dependency for the existing backend verification utility. Public title metadata contains multiple Ramayana films, so selecting one and a provider arbitrarily would not reproduce the reported failure. No user session was accessed, premium account created, or authorization bypass attempted.

For an actual device acceptance run, record the title's numeric identity, selected player, OS, and cold/warm start condition. Measure play tap to resolved source, initialized controller, and first rendered frame. Inspect the chosen master for audio groups without saving signed URLs or cookies. Confirm every advertised supported language switches audibly, seek/resume preserves playback, and replay/episode change cancels stale work. Compare distributions rather than promising a speedup from one run.

No tests are added or run by default under this repository's global policy. No production service restart or app deployment is implied by local changes.

## Primary sources consulted

- Apple, alternate audio declarations in multivariant playlists: https://developer.apple.com/documentation/http-live-streaming/adding-alternate-media-to-a-playlist
- Apple, media selection and asynchronous discovery: https://developer.apple.com/documentation/avfoundation/selecting-subtitles-and-alternative-audio-tracks
- Apple, AVPlayerItem initialization and metadata readiness: https://developer.apple.com/documentation/avfoundation/avplayeritem/automaticallyloadedassetkeys
- Android, querying and selecting supported native tracks: https://developer.android.com/media/media3/exoplayer/track-selection
- Android, LoadControl and player customization: https://developer.android.com/media/media3/exoplayer/customization
- Android, default buffer semantics, not a claim about VEIL's pinned version: https://developer.android.com/reference/androidx/media3/exoplayer/DefaultLoadControl
- Flutter, Rust/C ABI integration through FFI: https://docs.flutter.dev/resources/architectural-overview
- Flutter, FFI and avoiding blocking the UI thread: https://docs.flutter.dev/interop/dart-ffi
- reqwest, asynchronous clients and connection reuse: https://docs.rs/reqwest/latest/reqwest/
- GStreamer, Rust bindings and native runtime/plugin requirements: https://gstreamer.freedesktop.org/documentation/rust/stable/latest/docs/gstreamer/

These documents establish platform behavior and integration feasibility. Performance recommendations above are engineering inferences from those capabilities and this repository's call graph, not published benchmarks of VEIL.
