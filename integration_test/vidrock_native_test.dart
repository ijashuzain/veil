import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart'
    hide LocalStorage;
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:video_player/video_player.dart';
import 'package:veil/src/features/embeded_player/utils/playback_target.dart';
import 'package:veil/src/features/native_player/view/native_player_view.dart';
import 'package:veil/src/features/native_player/view/player_controls.dart';
import 'package:veil/src/shared/models/content_item.dart';
import 'package:veil/src/shared/models/playback_request.dart';
import 'package:veil/app/services/local_storage_services/local_storage_services.dart';
import 'package:veil/app/services/supabase_services/supabase_service.dart';

/// Opt-in live backend smoke test using the simulator's existing premium session.
/// `flutter test integration_test/vidrock_native_test.dart -d <simulator>`
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('VidRock resolves and plays The Polygamist S01E01 natively', (
    tester,
  ) async {
    PlatformInAppWebViewController.debugLoggingSettings.enabled = false;
    await LocalStorage.init();
    await SupabaseService.init();
    expect(
      SupabaseService.client?.auth.currentSession,
      isNotNull,
      reason: 'Sign in to a premium test account on the simulator first.',
    );
    const request = PlaybackRequest(
      item: ContentItem(
        id: 'tv-322430',
        remoteId: 322430,
        title: 'The Polygamist',
        subtitle: '',
        year: 2026,
        genre: 'Drama',
        type: 'TV Show',
        mediaType: 'tv',
        rating: 0,
        palette: [Colors.black],
        glyph: Icons.live_tv,
        description: '',
      ),
      server: PlaybackServer.seven,
    );
    var failed = false;
    NativePlayerView.debugOnDiagnostic = (event) {
      debugPrint('VidRock: $event');
      if (event['kind'] == 'failure' || event['kind'] == 'nativeError') {
        failed = true;
      }
    };
    addTearDown(() => NativePlayerView.debugOnDiagnostic = null);
    await tester.pumpWidget(
      MaterialApp(
        home: NativePlayerView(
          entryUrl: playbackTargetFor(request)!.url,
          title: request.item.title,
          request: request,
        ),
      ),
    );
    final deadline = DateTime.now().add(const Duration(seconds: 180));
    var retries = 0;
    VideoPlayerController? controller;
    while (DateTime.now().isBefore(deadline)) {
      await tester.pump(const Duration(milliseconds: 500));
      final video = find.byType(VideoPlayer);
      if (video.evaluate().isNotEmpty) {
        controller = tester.widget<VideoPlayer>(video).controller;
        if (controller.value.position >= const Duration(seconds: 3)) break;
      }
      if (failed) {
        final retry = find.byKey(const ValueKey('native-player-retry'));
        if (retries == 1 || retry.evaluate().isEmpty) break;
        retries++;
        failed = false;
        await tester.tap(retry);
      }
    }
    expect(
      controller,
      isNotNull,
      reason:
          'Resolver must hand off to native video. ${tester.widgetList<Text>(find.byType(Text)).map((text) => text.data).whereType<String>().join(" | ")}',
    );
    expect(controller!.value.errorDescription, isNull);
    expect(controller.value.duration, greaterThan(const Duration(minutes: 20)));
    expect(
      controller.value.position,
      greaterThanOrEqualTo(const Duration(seconds: 3)),
    );
    if (find.byKey(const ValueKey('native-player-seek')).evaluate().isEmpty) {
      await tester.tap(find.byKey(const ValueKey('native-player-tap-surface')));
      await tester.pump(const Duration(milliseconds: 300));
    }
    tester
        .widget<PlayerSeekBar>(find.byKey(const ValueKey('native-player-seek')))
        .onChangeEnd(45000);
    final seekDeadline = DateTime.now().add(const Duration(seconds: 75));
    while (DateTime.now().isBefore(seekDeadline) &&
        controller.value.position < const Duration(seconds: 47)) {
      await tester.pump(const Duration(milliseconds: 500));
    }
    debugPrint(
      'VidRock seek state: playing=${controller.value.isPlaying} buffering=${controller.value.isBuffering} position=${controller.value.position} buffered=${controller.value.buffered} error=${controller.value.errorDescription}',
    );
    expect(
      controller.value.position,
      greaterThanOrEqualTo(const Duration(seconds: 47)),
    );
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });
}
