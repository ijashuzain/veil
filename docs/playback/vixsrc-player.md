# VixSrc native Player 4

Player 4 is `PlaybackServer.eight` / `NativeProvider.vixsrc`. Legacy server four
remains VidLink, preserving existing history identities. Movie and TV requests
use the current native content identity, mapped to VixSrc `/movie/{tmdbId}` or
`/tv/{tmdbId}/{season}/{episode}` before resolution.

## Configuration and platforms

Default origin: `https://vixsrc.to`. Once the custom domain is active, rebuild
with `--dart-define=VIXSRC_BASE_URL=https://watch.is-live.dev`.

Player 4 targets Android/iOS. The selection is disabled on web because this
provider is not implemented in the backend/web playback bridge.

## Playback and audio

The existing provider WebView captures the HLS master, including extensionless
playlist URLs. VixSrc child playlists are rejected to avoid losing alternate
audio groups. The WebView is disposed before native playback. Device-session
headers/cookies are applied to native handoff without importing desktop cookies.

Open **Quality** or **Subtitles**, then select the **Audio** tab. Supported native
players enumerate actual audio tracks through video_player. Selection uses the
native track ID and reads the selection back without replacing the controller,
seeking, or restarting playback. The tab is available to all native providers
when the platform supports it. No tracks are inferred from movie metadata.
If only English and Italian appear, those are the choices reported for that
loaded source. Veil does not apply a language allowlist. Another title or source
may expose different languages; subtitles do not count as audio tracks.

## Source failures

Player 4 offers native retry when resolution fails. The interactive verification
screen and action have been removed at the user's request. A 403 alone is not
treated as proof that user verification is required. Failure to obtain a master
reports: "No playable VixSrc source was resolved. Retry or select another player."

## Recorded checks

- 69 focused Flutter tests passed (routing, history, controls, audio and resolver).
- 5 JavaScript capture tests passed.
- `flutter analyze --no-pub`: three existing warnings in `ad_service.dart`
  (lines 200 and 261) and `social_repository.dart` (line 915); no new diagnostics.
- iOS simulator build succeeded. An earlier live Interstellar probe failed at
  resolution. Its verification error was inferred from HTTP 403, not proof of
  the failure's cause. Native VixSrc playback, language switching, seeking and
  Android device behavior remain unverified by that probe.

Run the live check after provider access works in the device's WebView session:

```sh
flutter test --no-pub integration_test/vixsrc_native_test.dart -d <device-id>
```

The live probe requires a captured master, three seconds of native playback,
at least two reported audio tracks, selection readback and playback after a seek.
It does not verify the spoken language by listening. Desktop browser Cloudflare
verification is not evidence of access from the app's WebView or backend.
