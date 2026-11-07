import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import 'package:veil/src/features/native_player/utils/language_labels.dart';
import 'package:veil/src/features/native_player/view/player_controls.dart';

/// Enumerates native track IDs; manifest labels are not selectable platform IDs.
class AudioTrackPanel extends StatefulWidget {
  const AudioTrackPanel({super.key, required this.controller});

  final VideoPlayerController controller;

  @override
  State<AudioTrackPanel> createState() => _AudioTrackPanelState();
}

class _AudioTrackPanelState extends State<AudioTrackPanel> {
  List<VideoAudioTrack> _tracks = [];
  bool _busy = true;
  String? _message;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(AudioTrackPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      _tracks = [];
      _load();
    }
  }

  Future<void> _load({String? selectId}) async {
    final controller = widget.controller;
    final generation = ++_generation;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      if (!controller.isAudioTrackSupportAvailable()) {
        if (mounted && generation == _generation) {
          setState(
            () => _message = 'Audio selection is unavailable on this platform.',
          );
        }
        return;
      }
      if (selectId != null) {
        await controller
            .selectAudioTrack(selectId)
            .timeout(const Duration(seconds: 10));
      }
      if (!mounted ||
          generation != _generation ||
          controller != widget.controller) {
        return;
      }
      final tracks = await controller.getAudioTracks().timeout(
        const Duration(seconds: 10),
      );
      if (!mounted ||
          generation != _generation ||
          controller != widget.controller) {
        return;
      }
      setState(() {
        _tracks = tracks;
        if (tracks.isEmpty) {
          _message = 'No selectable audio tracks reported by this stream.';
        }
      });
    } catch (_) {
      if (mounted &&
          generation == _generation &&
          controller == widget.controller) {
        setState(
          () => _message = selectId == null
              ? 'Could not load audio tracks. Try again.'
              : 'Could not switch audio. Refresh tracks and try again.',
        );
      }
    } finally {
      if (mounted && generation == _generation) setState(() => _busy = false);
    }
  }

  String _label(VideoAudioTrack track, int index) {
    final label = track.label?.trim() ?? '';
    final language = track.language?.trim() ?? '';
    if (label.isEmpty && (language.isEmpty || language == 'und')) {
      return 'Audio track ${index + 1}';
    }
    return subtitleLanguageLabel(label.isEmpty ? language : label, language);
  }

  @override
  Widget build(BuildContext context) => ListView(
    key: const ValueKey('native-audio-track-list'),
    padding: const EdgeInsets.only(bottom: 10),
    children: [
      if (_busy)
        const Padding(
          padding: EdgeInsets.all(14),
          child: Text(
            'Loading audio…',
            style: TextStyle(color: Colors.white60),
          ),
        ),
      if (_message != null)
        Padding(
          padding: const EdgeInsets.all(14),
          child: Text(_message!, style: const TextStyle(color: Colors.white60)),
        ),
      for (var i = 0; i < _tracks.length; i++)
        IgnorePointer(
          ignoring: _busy,
          child: PlayerPanelRow(
            key: ValueKey('native-audio-track-${_tracks[i].id}'),
            label: _label(_tracks[i], i),
            selected: _tracks[i].isSelected,
            onTap: () {
              if (!_busy && !_tracks[i].isSelected) {
                _load(selectId: _tracks[i].id);
              }
            },
          ),
        ),
      if (!_busy && widget.controller.isAudioTrackSupportAvailable())
        PlayerAction(
          key: const ValueKey('native-audio-refresh'),
          label: 'Refresh audio tracks',
          icon: Icons.refresh,
          onTap: _load,
        ),
    ],
  );
}
