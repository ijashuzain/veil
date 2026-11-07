# VixSrc Player 4 Implementation Plan

> Execute inline using executing-plans; no delegation or commits requested.

**Goal:** Add native VixSrc Player 4 and real audio-track selection on mobile.

**Architecture:** Extend the existing provider resolver and server selection.
Capture a validated HLS master in the provider WebView, dispose the resolver,
and select audio using the existing video_player controller.

**Tech Stack:** Flutter, video_player 2.14.1, flutter_inappwebview, Dart tests.

## Global constraints

- Preserve existing dirty worktree changes and persisted server indices.
- Default domain `https://vixsrc.to`; override `VIXSRC_BASE_URL`.
- Android/iOS native support; explicit unavailable state on web.
- No generated-file edits or automatic provider fallback.

## Task 1: Provider routing and persistence

- [x] Append `PlaybackServer.eight` and `NativeProvider.vixsrc`.
- [x] Update `playback_target.dart`, `provider_stream_resolver.dart`,
  `detail_playback_server_sheet.dart`, `detail_view.dart` and history guards.
- [x] Add provider movie/episode mapping and selection/history tests.

## Task 2: Capture and handoff

- [x] Extend `cinesrc_stream_resolver.dart` expected origin and VixSrc errors.
- [x] Extend `stream_capture_script.dart` for extensionless provider playlists,
  require VixSrc master capture, and trigger visible play controls muted.
- [x] Test master retention and script behavior with
  `node --test test/stream_capture_script_test.mjs` and Flutter resolver tests.

## Task 3: Audio panel

- [x] Add a focused audio panel widget using `getAudioTracks()` and
  `selectAudioTrack(track.id)`, capability checks, loading/error states and
  controller identity guards.
- [x] Wire Audio tab in `native_player_view.dart`; retain existing tab indices.
- [x] Test real controller delegation through a fake video platform, including
  failed switching and unchanged position/controller.

## Task 4: Verification

- [x] Run focused playback, provider, history, audio and selection tests.
- [x] Run `flutter analyze`.
- [x] Run opt-in VixSrc integration probe on a booted iOS simulator; report
  source resolution and native audio/seek results without signed URLs.
- [ ] Confirm successful live playback/audio switching on an available VixSrc
  source. Earlier HTTP 403 was insufficient to attribute the failure to
  verification; see `docs/playback/vixsrc-player.md` for results.
