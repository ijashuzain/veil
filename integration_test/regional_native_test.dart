import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:video_player/video_player.dart';
import 'package:veil/src/features/embeded_player/utils/playback_target.dart';
import 'package:veil/src/features/native_player/view/native_player_view.dart';
import 'package:veil/src/shared/models/content_item.dart';
import 'package:veil/src/shared/models/playback_request.dart';

/// Opt-in network/device tests; never log signed media URLs or session headers.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const filter = String.fromEnvironment('REGIONAL_CASE');
  final cases = [
    (
      'vidnest-tv-control',
      PlaybackServer.ten,
      1396,
      'Breaking Bad',
      2008,
      true,
    ),
    (
      'moviebox-movie',
      PlaybackServer.nine,
      1069945,
      'Manjummel Boys',
      2024,
      false,
    ),
    (
      'moviebox-tv',
      PlaybackServer.nine,
      228658,
      'Kerala Crime Files',
      2023,
      true,
    ),
    ('vidnest-movie', PlaybackServer.ten, 1149791, 'Premalu', 2024, false),
    (
      'vidnest-tv',
      PlaybackServer.ten,
      228658,
      'Kerala Crime Files',
      2023,
      true,
    ),
    ('vidzee-movie', PlaybackServer.eleven, 1084812, 'Aavesham', 2024, false),
    (
      'vidzee-tv',
      PlaybackServer.eleven,
      228658,
      'Kerala Crime Files',
      2023,
      true,
    ),
  ];
  for (final sample in cases) {
    if (filter.isNotEmpty && !filter.split(',').contains(sample.$1)) continue;
    testWidgets('${sample.$1} native playback, seek and audio inventory', (
      tester,
    ) async {
      PlatformInAppWebViewController.debugLoggingSettings.enabled = false;
      NativePlayerView.debugOnDiagnostic = (event) =>
          debugPrint('Regional ${sample.$1}: $event');
      final request = PlaybackRequest(
        item: ContentItem(
          id: '${sample.$6 ? 'tv' : 'movie'}-${sample.$3}',
          remoteId: sample.$3,
          title: sample.$4,
          year: sample.$5,
          type: sample.$6 ? 'TV Show' : 'Movie',
          subtitle: '',
          genre: '',
          rating: 0,
          palette: const [Colors.black],
          glyph: Icons.movie,
          description: '',
        ),
        server: sample.$2,
      );
      try {
        await tester.pumpWidget(
          MaterialApp(
            home: NativePlayerView(
              entryUrl: playbackTargetFor(request)!.url,
              title: request.item.title,
              request: request,
            ),
          ),
        );
        VideoPlayerController? controller;
        final deadline = DateTime.now().add(const Duration(seconds: 115));
        while (DateTime.now().isBefore(deadline)) {
          await tester.pump(const Duration(milliseconds: 500));
          if (find
              .byKey(const ValueKey('native-player-retry'))
              .evaluate()
              .isNotEmpty) {
            break;
          }
          if (find.byType(VideoPlayer).evaluate().isNotEmpty) {
            controller = tester
                .widget<VideoPlayer>(find.byType(VideoPlayer))
                .controller;
            if (controller.value.position >= const Duration(seconds: 4)) break;
          }
        }
        final message = tester
            .widgetList<Text>(find.byType(Text))
            .map((t) => t.data)
            .whereType<String>()
            .join(' | ');
        expect(controller, isNotNull, reason: message);
        expect(controller!.value.errorDescription, isNull);
        expect(
          controller.value.duration,
          greaterThan(const Duration(minutes: 5)),
        );
        expect(
          controller.value.position,
          greaterThanOrEqualTo(const Duration(seconds: 4)),
          reason: message,
        );
        if (controller.isAudioTrackSupportAvailable()) {
          final tracks = await controller.getAudioTracks();
          debugPrint(
            'Regional ${sample.$1}: audio=${tracks.map((t) => '${t.language}:${t.label}:${t.isSelected}').join(',')}',
          );
        }
        await controller
            .seekTo(const Duration(seconds: 90))
            .timeout(const Duration(seconds: 25));
        final seekDeadline = DateTime.now().add(const Duration(seconds: 30));
        while (DateTime.now().isBefore(seekDeadline) &&
            controller.value.position < const Duration(seconds: 92)) {
          await tester.pump(const Duration(milliseconds: 500));
        }
        expect(
          controller.value.position,
          greaterThanOrEqualTo(const Duration(seconds: 92)),
        );
        await controller.pause();
        await tester.pump(const Duration(milliseconds: 500));
        expect(controller.value.isPlaying, isFalse);
        await controller.play();
        await tester.pump(const Duration(seconds: 2));
        expect(controller.value.isPlaying, isTrue);
        if (sample.$1 == 'moviebox-tv') {
          if (find
              .byKey(const ValueKey('native-player-quality'))
              .evaluate()
              .isEmpty) {
            await tester.tap(
              find.byKey(const ValueKey('native-player-tap-surface')),
            );
            await tester.pump(const Duration(milliseconds: 400));
          }
          await tester.tap(find.byKey(const ValueKey('native-player-quality')));
          await tester.pump();
          expect(find.text('1080p'), findsOneWidget);
          await tester.tap(find.text('1080p'));
          final qualityDeadline = DateTime.now().add(
            const Duration(seconds: 50),
          );
          VideoPlayerController? replacement;
          while (DateTime.now().isBefore(qualityDeadline)) {
            await tester.pump(const Duration(milliseconds: 500));
            if (find.byType(VideoPlayer).evaluate().isNotEmpty) {
              replacement = tester
                  .widget<VideoPlayer>(find.byType(VideoPlayer))
                  .controller;
              if (replacement != controller &&
                  replacement.value.isPlaying &&
                  replacement.value.position >= const Duration(seconds: 94))
                break;
            }
          }
          expect(replacement, isNot(same(controller)));
          expect(replacement?.value.isPlaying, isTrue);
          expect(
            replacement?.value.position,
            greaterThanOrEqualTo(const Duration(seconds: 94)),
          );
          debugPrint('Regional ${sample.$1}: PASS native MP4 quality switch');
        }
        debugPrint(
          'Regional ${sample.$1}: PASS native playback/seek/pause/resume',
        );
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 1));
        NativePlayerView.debugOnDiagnostic = null;
      }
    }, timeout: const Timeout(Duration(minutes: 3)));
  }
}
