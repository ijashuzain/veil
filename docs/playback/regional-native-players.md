# Native Players 5–7

## Mapping

| UI | Persisted server | Provider | Transport |
|---|---|---|---|
| Player 5 | `nine` | MovieBox | Direct MP4 |
| Player 6 | `ten` | VidNest | Captured HLS or validated MP4 |
| Player 7 | `eleven` | VidZee | Captured HLS or validated MP4 |

Legacy identities remain unchanged. The new players are integrated into the
movie/episode sheet, in-player episode selection and history/resume. They use
Android/iOS native playback; web selections are explicitly disabled until their
backend transport is implemented. No automatic cross-provider fallback is used.

## Resolution rules

MovieBox obtains a fresh guest catalog session, searches at most two pages and
matches title, release year and movie/series type. It handles TV catalog suffixes
such as `S1-S2` without treating them as part of the show's title. Original-audio
edition IDs are read from provider metadata. For Malayalam originals, an explicit
Malayalam audio edition is preferred when uniquely available: the sampled original
Kerala Crime Files subject incorrectly exposed a Hindi-tagged native track.
Subtitle editions are not audio editions. Missing/ambiguous identities fail rather
than play the first search result. TV season/episode coordinates are checked and
never replaced with movie `(0,0)` fallback coordinates.

The catalog guest token stays on the catalog origin. The media handoff contains
only provider User-Agent/Referer headers, fresh MP4 URL and quality alternatives.
MovieBox's custom IDs remain strings. Quality changes preserve MP4 format and
position instead of forcing every source through HLS.

VidNest and VidZee resolve from their own provider pages using the existing
headless capture lifecycle. Browser playback is muted and the WebView is disposed
before native video starts. Their Origin/Referer pair is preserved for CDN access.
Direct MP4 is identified by a bounded range probe and MP4 signature; HTML and
truncated playlists are rejected. HLS audio-group masters retain the existing
preservation rules. Player 7 does not use the old third-party VidZee HTTP adapter.

## Live native results

Device: iPhone 17e simulator, iOS 26.5. Each passing row initialized native video,
advanced at least four seconds, sought to 90 seconds and continued beyond 92,
then passed pause/resume. These are short sampled checks, not whole-title tests.

| Provider | Sample | Final result | Native audio inventory |
|---|---|---|---|
| MovieBox | Manjummel Boys (2024), TMDB 1069945 | PASS, MP4 | `ml`, Malayalam |
| MovieBox | Kerala Crime Files S1E1, TMDB 228658 | PASS, MP4; also switched to 1080p with position retained | `ml`, Malayalam |
| VidNest | Premalu (2024), TMDB 1149791 | PASS, HLS | Unknown language |
| VidNest | Breaking Bad S1E1, TMDB 1396 | PASS, HLS | Empty selectable-track list |
| VidZee | Aavesham (2024), TMDB 1084812 | PASS, HLS | Empty selectable-track list |
| VidZee | Kerala Crime Files S1E1, TMDB 228658 | PASS, HLS | Empty selectable-track list |
| VidNest | Kerala Crime Files S1E1, TMDB 228658 | No source captured within 25 seconds | Not reached |

MovieBox initially failed series matching because the catalog title included the
season range. That was fixed and retested. The original MovieBox editions returned
unknown/Hindi audio tags; explicit Malayalam editions returned Malayalam tags.
Tags do not independently verify spoken dialogue. No Malayalam listening test,
physical-device test or Android device run was performed. An empty selectable
audio list does not prove the stream is silent; in-band audio may not be exposed
as a selectable group by the platform.

## Checks and reproduction

- 96 focused Flutter tests passed.
- Six JavaScript capture tests passed.
- `flutter analyze --no-pub`: three pre-existing warnings in ad/social services;
  no new diagnostics.
- MP4 quality switching is exercised on the simulator, where real AVPlayer
  disposal/handoff is available, rather than inferred from a fake video platform.

```sh
flutter test --no-pub integration_test/regional_native_test.dart -d <device-id>
```

All cases include the known-failing VidNest Kerala sample to retain visibility
of sampled coverage. To run a subset, use `--dart-define=REGIONAL_CASE=` followed
by comma-separated keys: `moviebox-movie`, `moviebox-tv`, `vidnest-movie`,
`vidnest-tv`, `vidnest-tv-control`, `vidzee-movie`, `vidzee-tv`.

Source URLs and guest credentials are intentionally excluded from diagnostics.
