# Playback mobile patch preflight: December 20, 2026

Status: **not published**.

## Blocking authentication

`shorebird account whoami --json` and `shorebird releases list --json` both failed with exit 70. The Shorebird auth service rejected the stored credentials with `invalid_grant` (invalid or expired refresh token). The user must complete `shorebird login` on this Mac. No account token was read or printed, and no patch/release upload was attempted.

The installed CLI bootstrapped successfully and reports version 1.6.138. No native/asset compatibility override was used. Current source version is `1.1.1+13`; prior deployment notes mention `1.1.0+12` and `1.1.1+13`, but live target inventory could not be fetched while unauthenticated. Those old notes are not proof of the current release inventory.

## Compatibility and scope

- The committed Dart capture changes in `d07012e` are candidates for an OTA patch after version-specific native dependency compatibility validation. This is not yet a passed dry run.
- Native Java/Objective-C changes in `9be9a6b` cannot be delivered by Shorebird Dart patches. A new native store release is required to distribute them.
- Release preflight found that `pubspec.yaml` has no local plugin override and `.dart_tool/package_config.json` resolves hosted `video_player_android-2.12.2` and `video_player_avfoundation-2.12.1`. It does not resolve the vendored `packages/` files edited for native fixes. Consequently, the earlier successful iOS simulator build did not compile those vendored fixes. Native integration must be wired and compiled explicitly in a separate native-release workflow.
- Existing uncommitted volume-boost work must not enter the playback patch build. Use an isolated version-specific worktree and the original release's native dependency baseline. The current `video_player` dependency declaration differs from the known October store baseline, so building the main tree and forcing native-diff warnings is not safe.
- Backend resolver/proxy optimizations are a separate server deployment. A mobile patch will not deploy them.

## Resume after authentication

1. Confirm the authenticated app and live release inventory.
2. Prepare a clean, version-specific source tree containing only the compatible Dart playback changes on top of the latest published patch source. Keep prior fixes and original native dependency baselines intact.
3. Run the Shorebird dry run without native/asset override flags. If compatibility fails, stop rather than force upload.
4. Publish/verify the compatible patch following the project's staging/stable policy. Report exact platform, release version, patch number, and track only after confirmation from Shorebird.
5. Handle the native fixes through a separately versioned store release, not by claiming the OTA patch contains them.

No tests, phone installation, production backend restart, store release, or OTA publication was performed during this preflight.

Official Shorebird guidance:
- https://docs.shorebird.dev/flutter-concepts/plugins-and-native-code/
- https://docs.shorebird.dev/code-push/troubleshooting/
