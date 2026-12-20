import 'package:flutter/foundation.dart';
import 'package:video_player/video_player.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

/// Highest volume the in-app player accepts. Values above 1.0 are amplified by
/// the forked platform plugins in `packages/`. Web keeps the HTML 0..1 range.
const double kMaxPlayerVolume = kIsWeb ? 1.0 : 2.0;

/// Sets [volume] (0..[kMaxPlayerVolume]) on [controller].
///
/// `VideoPlayerController.setVolume` clamps to 1.0, so boosted values are sent
/// straight to the platform after the controller state is updated.
Future<void> setPlayerVolume(
  VideoPlayerController controller,
  double volume,
) async {
  final value = volume.clamp(0.0, kMaxPlayerVolume);
  await controller.setVolume(value);
  if (value <= 1.0 || !controller.value.isInitialized) return;
  await VideoPlayerPlatform.instance.setVolume(
    // ignore: invalid_use_of_visible_for_testing_member
    controller.playerId,
    value,
  );
}
