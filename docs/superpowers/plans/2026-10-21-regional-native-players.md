# Regional native players implementation

User mapping: Player 5 MovieBox, Player 6 VidNest, Player 7 VidZee.
Append persisted servers nine, ten and eleven; preserve all prior identities.
Android/iOS use native playback. New web selections remain explicitly unavailable
until a backend transport is implemented. No automatic cross-provider fallback.

## Tasks

- [x] Add MovieBox HTTP resolver: fresh guest catalog session, bounded search,
  exact title/year/type match, original-audio subject from edition metadata,
  explicit episode validation, discovered player domain, direct MP4 + headers.
  Reject ambiguous/wrong-year titles and never fall back from TV to movie.
- [x] Map VidNest/VidZee to first-party pages in the existing capture resolver.
  Capture HLS or validated direct MP4, preserve request headers and audio masters,
  dispose WebView before native playback. Keep legacy third-party VidZee adapter
  unused rather than rely on an unverified external resolver for Player 7.
- [x] Wire player sheet, episode selection, history and resume identities.
  Ensure quality changes retain MP4/HLS format.
- [x] Add deterministic resolver/matching/capture/routing tests.
- [x] Live native matrix: film plus episode for each provider; record resolution,
  initialization, advancing video, audio metadata, seek, pause/resume and errors.
- [x] Run analysis and focused regression tests, document actual results and
  launch app on iPhone 17e. No audible Malayalam claim without a listener.

Results: `docs/playback/regional-native-players.md`. All three providers passed
native film/series samples; VidNest Kerala Crime Files remained unavailable in
the sampled session. MovieBox Malayalam originals prefer the explicit Malayalam
audio edition when uniquely listed, avoiding observed incorrect original tags.
