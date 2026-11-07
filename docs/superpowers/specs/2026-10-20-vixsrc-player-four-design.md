# VixSrc native Player 4

Approved scope: add VixSrc as Player 4, with native audio-track selection.

## Routing and source resolution

Append a new persisted server identity; do not reuse legacy server four (VidLink).
Player 4 resolves movies and TV episodes through `https://vixsrc.to`, configurable
with `VIXSRC_BASE_URL` for the future custom domain. Use the existing mobile
WebView capture lifecycle, then dispose it before native playback. Retain the
HLS master rather than a detached video rendition. Source resolution failures
must produce a clear retry error, not silently change providers or infer that
verification is required from an HTTP 403 alone.

## Native audio controls

Use installed video_player audio capability, enumeration and selection APIs.
Expose an Audio tab alongside Subtitles and Quality on supported platforms.
Only enumerate actual native tracks; never invent language choices from title
metadata. Read selection back after changing it. Handle empty lists, unsupported
platforms, failed selection and stale async results after episode/controller
changes. Switching audio must not recreate the controller or reset position.

## Platforms and persistence

Support Android/iOS native playback. Explicitly mark Player 4 unavailable on web
until its backend and web audio bridge are implemented. Preserve Player 4 in
history/resume and episode selection. Existing native-player controls and user
changes remain intact.

## Verification

Focused tests cover routing, provider errors, capture of extensionless HLS,
master retention, audio selection/failure/unsupported state, and history.
Run static analysis and an opt-in simulator probe. Report live Cloudflare or
source failures separately from passing deterministic tests.

## Follow-up: remove visible verification

The user requested removal of the verification flow after identifying source
availability as the issue. Player 4 remains native-only, with retry on failure.
Audio choices remain an unfiltered inventory of tracks from the loaded source.
