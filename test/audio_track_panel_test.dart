import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:video_player/video_player.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart'
    as platform;
import 'package:veil/src/features/native_player/view/audio_track_panel.dart';
import 'package:veil/src/features/native_player/view/player_controls.dart';

void main() {
  late _AudioPlatform fake;
  late VideoPlayerController controller;

  setUp(() async {
    fake = _AudioPlatform();
    final previous = platform.VideoPlayerPlatform.instance;
    platform.VideoPlayerPlatform.instance = fake;
    controller = VideoPlayerController.networkUrl(
      Uri.parse('https://cdn.example/master.m3u8'),
    );
    await controller.initialize();
    addTearDown(() async {
      await controller.dispose();
      platform.VideoPlayerPlatform.instance = previous;
    });
  });

  Future<void> showPanel(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: AudioTrackPanel(controller: controller)),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'selects native track ID without replacing player or resetting position',
    (tester) async {
      await controller.seekTo(const Duration(minutes: 5));
      await controller.play();
      await showPanel(tester);
      expect(find.text('Italian'), findsOneWidget);
      expect(find.text('English'), findsOneWidget);
      await tester.tap(find.text('English'));
      await tester.pumpAndSettle();
      expect(fake.selectedIds, ['eng-2']);
      expect(fake.created, 1);
      expect(fake.seeks, [const Duration(minutes: 5)]);
      expect(controller.value.isPlaying, isTrue);
      expect(
        tester
            .widget<PlayerPanelRow>(
              find.byKey(const ValueKey('native-audio-track-eng-2')),
            )
            .selected,
        isTrue,
      );
      await controller.pause();
    },
  );

  testWidgets('failed selection retains prior track and exposes refresh', (
    tester,
  ) async {
    fake.failSelection = true;
    await showPanel(tester);
    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();
    expect(
      find.text('Could not switch audio. Refresh tracks and try again.'),
      findsOneWidget,
    );
    expect(
      tester
          .widget<PlayerPanelRow>(
            find.byKey(const ValueKey('native-audio-track-ita-1')),
          )
          .selected,
      isTrue,
    );
    fake.failSelection = false;
    await tester.tap(find.byKey(const ValueKey('native-audio-refresh')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<PlayerPanelRow>(
            find.byKey(const ValueKey('native-audio-track-eng-2')),
          )
          .selected,
      isTrue,
    );
  });

  testWidgets('unsupported and empty inventories do not invent languages', (
    tester,
  ) async {
    fake.supported = false;
    await showPanel(tester);
    expect(
      find.text('Audio selection is unavailable on this platform.'),
      findsOneWidget,
    );
    expect(find.text('English'), findsNothing);
    expect(fake.enumerations, 0);
    await tester.pumpWidget(const SizedBox.shrink());
    fake.supported = true;
    fake.empty = true;
    await showPanel(tester);
    expect(
      find.text('No selectable audio tracks reported by this stream.'),
      findsOneWidget,
    );
    expect(find.text('English'), findsNothing);
  });

  testWidgets(
    'late enumeration after disposal does not update a closed panel',
    (tester) async {
      final pending = Completer<List<platform.VideoAudioTrack>>();
      fake.pending = pending.future;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: AudioTrackPanel(controller: controller)),
        ),
      );
      await tester.pump();
      await tester.pumpWidget(const SizedBox.shrink());
      pending.complete([]);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('old controller audio result cannot replace new episode tracks', (
    tester,
  ) async {
    final pending = Completer<List<VideoAudioTrack>>();
    final previous = _TracksController(pending.future);
    final next = _TracksController(
      Future.value([
        const VideoAudioTrack(
          id: 'new',
          label: 'English',
          language: 'eng',
          isSelected: true,
        ),
      ]),
    );
    addTearDown(previous.dispose);
    addTearDown(next.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: AudioTrackPanel(controller: previous)),
      ),
    );
    await tester.pump();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: AudioTrackPanel(controller: next)),
      ),
    );
    await tester.pumpAndSettle();
    pending.complete([
      const VideoAudioTrack(
        id: 'old',
        label: 'Old episode audio',
        language: 'und',
        isSelected: true,
      ),
    ]);
    await tester.pumpAndSettle();
    expect(find.text('Old episode audio'), findsNothing);
    expect(find.text('English'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}

class _TracksController extends VideoPlayerController {
  _TracksController(this.tracks)
    : super.networkUrl(Uri.parse('https://cdn.example/master.m3u8'));
  final Future<List<VideoAudioTrack>> tracks;
  @override
  bool isAudioTrackSupportAvailable() => true;
  @override
  Future<List<VideoAudioTrack>> getAudioTracks() => tracks;
}

class _AudioPlatform extends platform.VideoPlayerPlatform {
  final events = <int, StreamController<platform.VideoEvent>>{};
  final selectedIds = <String>[];
  final seeks = <Duration>[];
  bool supported = true;
  bool empty = false;
  bool failSelection = false;
  String selected = 'ita-1';
  int created = 0;
  int enumerations = 0;
  Future<List<platform.VideoAudioTrack>>? pending;

  @override
  Future<void> init() async {}
  @override
  Future<int?> createWithOptions(platform.VideoCreationOptions options) async =>
      ++created;
  @override
  Stream<platform.VideoEvent> videoEventsFor(int playerId) {
    final stream = events[playerId] =
        StreamController<platform.VideoEvent>.broadcast();
    scheduleMicrotask(
      () => stream.add(
        platform.VideoEvent(
          eventType: platform.VideoEventType.initialized,
          duration: const Duration(hours: 2),
          size: const Size(1280, 720),
        ),
      ),
    );
    return stream.stream;
  }

  @override
  bool isAudioTrackSupportAvailable() => supported;
  @override
  Future<List<platform.VideoAudioTrack>> getAudioTracks(int playerId) async {
    enumerations++;
    if (pending != null) return pending!;
    return empty
        ? []
        : [
            platform.VideoAudioTrack(
              id: 'ita-1',
              label: null,
              language: 'ita',
              isSelected: selected == 'ita-1',
            ),
            platform.VideoAudioTrack(
              id: 'eng-2',
              label: null,
              language: 'eng',
              isSelected: selected == 'eng-2',
            ),
          ];
  }

  @override
  Future<void> selectAudioTrack(int playerId, String trackId) async {
    if (failSelection) throw StateError('selection failed');
    selectedIds.add(trackId);
    selected = trackId;
  }

  @override
  Future<void> setLooping(int playerId, bool looping) async {}
  @override
  Future<void> setVolume(int playerId, double volume) async {}
  @override
  Future<void> setPlaybackSpeed(int playerId, double speed) async {}
  @override
  Future<void> play(int playerId) async {}
  @override
  Future<void> pause(int playerId) async {}
  @override
  Future<void> seekTo(int playerId, Duration position) async =>
      seeks.add(position);
  @override
  Future<Duration> getPosition(int playerId) async =>
      seeks.lastOrNull ?? Duration.zero;
  @override
  Future<void> dispose(int playerId) async => events.remove(playerId)?.close();
}
