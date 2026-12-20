# Playback mobile patch preflight: December 20, 2026

Status: **not published**.

## Blocking authentication

`shorebird account whoami --json` and `shorebird releases list --json` both failed with exit 70. The Shorebird auth service rejected the stored credentials with `invalid_grant` (invalid or expired refresh token). Local publication requires the user to complete `shorebird login` on this Mac, unless the existing Codemagic route is used instead. No account token was read or printed, and no patch/release upload was attempted.

The installed CLI bootstrapped successfully and reports version 1.6.138. No native/asset compatibility override was used. Current source version is `1.1.1+13`; prior deployment notes mention `1.1.0+12` and `1.1.1+13`, but live target inventory could not be fetched while unauthenticated. Those old notes are not proof of the current release inventory.

## Codemagic alternative verified

The user confirmed the configured include pattern is `v*-p*`. Authoritative remote tags include `v1.0.4+10-p1` and `v1.0.4+10-p2`. GitHub's check-runs API confirms commit `74239bb02975d1c5379ac3fa4733ced47bf1b595` (the p2 tag) completed the Codemagic `Patch` check successfully. Remote main `2e280a24d52d86b82e666af58286bd95fb850c49` has a successful `Release` check.

This establishes the historical CI route, not the current workflow's target release, commands, credentials, native-diff handling, or publication track. No workflow YAML exists in the repository. The existing Codemagic settings tab could not be inspected: browser automation is disconnected, AppleScript JavaScript is disabled, and screen access raised an OS permission dialog that was not approved. Local authentication is an alternative, not a requirement if authenticated Codemagic configuration becomes accessible.

Do not tag current HEAD blindly: compared with remote main, it contains 23 mobile/config files changed, including unrelated premium-account behavior and a different player dependency declaration. No tag was created or pushed. Resume through authenticated CI inspection or local Shorebird login, then establish a clean compatible source before triggering publication.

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

## Authenticated dry run (07:34-07:39 UTC)

Shorebird login verified. Live target: release `1.1.1+13` (Flutter 3.47.2, Android+iOS active), latest patches #7 Android and #8 iOS on stable (Nov 8). Clean worktree of committed HEAD (no uncommitted volume-boost work):

- iOS `--dry-run`: **failed**. Native diffs reported (1,240+ changed functions, many in `flutter_inappwebview_ios` and Swift stdlib specializations) plus an asset diff in `MaterialIcons-Regular.otf`. Not overridden.
- Android `--dry-run`: did not reach comparison. Gradle wrapper download failed with a network/SSL error locally.

Result: no tag pushed, nothing published. Native diffs may stem from Xcode toolchain differences or the `video_player ^2.14.1` dependency change; needs triage before any patch. Safer path for these playback + native audio fixes is a new store release (`1.1.2+14`).
