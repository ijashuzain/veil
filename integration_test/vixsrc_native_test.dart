import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:video_player/video_player.dart';
import 'package:veil/src/features/embeded_player/utils/playback_target.dart';
import 'package:veil/src/features/native_player/models/resolved_stream.dart';
import 'package:veil/src/features/native_player/repository/provider_stream_resolver.dart';
import 'package:veil/src/features/native_player/view/native_player_view.dart';
import 'package:veil/src/shared/models/content_item.dart';
import 'package:veil/src/shared/models/playback_request.dart';

/// Opt-in real provider probe. No login or desktop verification cookies required.
/// `flutter test integration_test/vixsrc_native_test.dart -d <device>`
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('VixSrc master plays natively and switches audio', (
    tester,
  ) async {
    PlatformInAppWebViewController.debugLoggingSettings.enabled = false;
    const request = PlaybackRequest(
      item: ContentItem(
        id: 'movie-157336',
        remoteId: 157336,
        title: 'Interstellar',
        subtitle: '',
        year: 2014,
        genre: 'Sci-Fi',
        type: 'Movie',
        rating: 8,
        palette: [Colors.black],
        glyph: Icons.movie,
        description: '',
      ),
      server: PlaybackServer.eight,
    );
    NativePlayerView.debugOnDiagnostic = (event) =>
        debugPrint('VixSrc: $event');
    addTearDown(() => NativePlayerView.debugOnDiagnostic = null);
    await tester.pumpWidget(
      MaterialApp(
        home: NativePlayerView(
          entryUrl: playbackTargetFor(request)!.url,
          title: request.item.title,
          request: request,
          resolverFactory: () => _MasterResolver(),
        ),
      ),
    );
    VideoPlayerController? controller;
    final deadline = DateTime.now().add(const Duration(seconds: 110));
    while (DateTime.now().isBefore(deadline)) {
      await tester.pump(const Duration(milliseconds: 500));
      if (find
          .byKey(const ValueKey('native-player-retry'))
          .evaluate()
          .isNotEmpty) {
        break;
      }
      final video = find.byType(VideoPlayer);
      if (video.evaluate().isNotEmpty) {
        controller = tester.widget<VideoPlayer>(video).controller;
        if (controller.value.position >= const Duration(seconds: 3)) break;
      }
    }
    expect(
      controller,
      isNotNull,
      reason: tester
          .widgetList<Text>(find.byType(Text))
          .map((t) => t.data)
          .whereType<String>()
          .join(' | '),
    );
    expect(
      controller!.value.position,
      greaterThanOrEqualTo(const Duration(seconds: 3)),
    );
    final tracks = await controller.getAudioTracks();
    debugPrint(
      'VixSrc audio: ${tracks.map((t) => '${t.language}:${t.isSelected}').join(', ')}',
    );
    expect(tracks.length, greaterThanOrEqualTo(2));
    final alternate = tracks.firstWhere((t) => !t.isSelected);
    await controller.selectAudioTrack(alternate.id);
    await tester.pump(const Duration(seconds: 2));
    expect(
      (await controller.getAudioTracks()).any(
        (t) => t.id == alternate.id && t.isSelected,
      ),
      isTrue,
    );
    await controller.seekTo(const Duration(seconds: 45));
    final seekDeadline = DateTime.now().add(const Duration(seconds: 30));
    while (DateTime.now().isBefore(seekDeadline) &&
        controller.value.position < const Duration(seconds: 47)) {
      await tester.pump(const Duration(milliseconds: 500));
    }
    expect(
      controller.value.position,
      greaterThanOrEqualTo(const Duration(seconds: 47)),
    );
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  }, timeout: const Timeout(Duration(minutes: 3)));
}

class _MasterResolver implements StreamResolver {
  final _inner = ProviderStreamResolver(providers: [NativeProvider.vixsrc]);
  @override
  Future<ResolvedStream> resolve(Uri url) async {
    final stream = await _inner.resolve(url);
    expect(
      stream.url,
      stream.masterUrl,
      reason: 'VixSrc must retain the audio-bearing master',
    );
    return stream;
  }

  @override
  Future<void> dispose() => _inner.dispose();
}
