# VidRock Player 3 Implementation Plan

**Goal:** Add VidRock as Player 3 and publish compatible Android/iOS Shorebird patches for 1.1.0+12 and 1.1.1+13.

**Architecture:** Append `PlaybackServer.seven`, preserving persisted server identities. Mobile uses the existing headless WebView resolver and native player; web uses the embedded VidRock player. Capture and validate extensionless HLS responses, and preserve native history and episode selection.

**Tech Stack:** Flutter, flutter_inappwebview, video_player, Shorebird.

## Constraints
- Dart-only changes; no new plugins, assets, permissions, or native code.
- Player 3 maps to VidRock, with same-provider embedded fallback.
- Keep unrelated working-tree edits out of deployment builds.
- Build each requested version with its original native dependency baseline.
- Run compatibility validation without overriding native/asset diff warnings.

## Tasks
- [x] Append server seven; add button/callback and movie/episode target routing.
- [x] Add VidRock provider mapping and resolver host; allow sufficient resolution time.
- [x] Capture text/arraybuffer HLS by MIME/body, and native-video extensionless sources.
- [x] Preserve server seven in Continue Watching and next-episode playback.
- [x] Test movie/episode routing, history, UI selection, and real script capture behavior.
- [x] Run focused Flutter tests/static analysis, live native iOS test, and web release build. Embedded web playback was not live-certified.
- [x] Prepare isolated release worktrees and backport Player 3 onto 1.1.0+12.
- [x] Validate and publish four stable patches, then verify Shorebird release records.

## Approved follow-up: backend-assisted playback

Direct VidRock playback resolves but returns intermittent upstream 502 responses and stalls during native seeks. Publication was stopped before upload. The user approved extending the existing backend before resuming deployment.

- Add provider-specific entry URLs/cache identities to the existing authenticated resolver.
- Buffer bounded VidRock media responses before committing HTTP headers; retry transient status/network/body failures with a finite timeout and attempt limit.
- Preserve Range and Content-Range, rewrite extensionless HLS children, and reject HTML/JSON error bodies even when upstream says 200.
- Keep media destinations server-derived and public-HTTPS validated, with redirect credential stripping and global bounded media concurrency.
- Route mobile Player 3 through the backend session; keep explicit VidRock embedded fallback. Close sessions after cancellation, episode changes, retry, and player disposal.
- Cover retry behavior, ranges, body validation, provider cache isolation, authentication, and Dart session lifecycle with tests.
- Verify live native playback/seek before deploying the backend and rebuilding four version-specific patches.

Initial checkpoint: all four direct-player Shorebird dry runs passed. Flutter focused tests: 57 passed; backport: 54 passed; JavaScript capture tests: 3 passed. Live seek verification was failing, and no patches had been published at that checkpoint.

## Final deployment

The backend-assisted implementation passed authenticated iOS playback and seek verification. The episode advanced to 47.148 seconds after a seek to 45 seconds; no player error. Seek recovery took approximately 30 seconds, so upstream latency remains a limitation.

| Release | Android stable patch | iOS stable patch |
| --- | --- | --- |
| 1.1.0+12 | #4 (725895) | #5 (725897) |
| 1.1.1+13 | #1 (725887) | #2 (725893) |

All four publications passed native/asset compatibility checks without override flags. Shorebird records verified stable and not rolled back. Backend health and the two existing API health checks passed.

Final checks: 63 focused Flutter tests on current source, 60 on the 1.1.0+12 backport, 15 backend tests locally and on VPS, 3 capture-script tests, and web release compilation passed. Static analysis reports only three pre-existing warnings in ad/social services. Web hosting was not redeployed.

Release worktrees are under `/var/folders/n4/h6n7qt9x4hl3d8f7rtw9zxy80000gn/T/opencode/veil-player3-12` (baseline `ece7154`) and `veil-player3-13` (baseline `2e280a2`). The older backport adds the Dart-only backend resolver without the newer release's native package dependency. Main working-tree password-reset edits were excluded from these builds.
