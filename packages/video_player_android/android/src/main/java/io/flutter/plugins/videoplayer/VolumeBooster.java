// Veil fork: amplifies ExoPlayer output above 100% with a LoudnessEnhancer.

package io.flutter.plugins.videoplayer;

import android.media.audiofx.LoudnessEnhancer;
import android.util.Log;
import androidx.annotation.NonNull;
import androidx.annotation.Nullable;
import androidx.media3.common.C;
import androidx.media3.common.Player;
import androidx.media3.exoplayer.ExoPlayer;

/**
 * Maps a requested volume in the range [0, {@link #MAX_VOLUME}] to ExoPlayer volume plus a
 * LoudnessEnhancer gain. Values up to 1.0 use ExoPlayer volume only. Values above 1.0 keep
 * ExoPlayer at full volume and add linear gain, so 2.0 is roughly twice the amplitude (+6 dB).
 */
final class VolumeBooster implements Player.Listener {
  static final double MAX_VOLUME = 2.0;
  private static final String TAG = "VolumeBooster";

  @NonNull private final ExoPlayer exoPlayer;
  @Nullable private LoudnessEnhancer enhancer;
  private int sessionId = C.AUDIO_SESSION_ID_UNSET;
  private double volume = 1.0;
  private boolean released = false;

  VolumeBooster(@NonNull ExoPlayer exoPlayer) {
    this.exoPlayer = exoPlayer;
    exoPlayer.addListener(this);
  }

  void setVolume(double requested) {
    volume = Math.max(0.0, Math.min(MAX_VOLUME, requested));
    exoPlayer.setVolume((float) Math.min(1.0, volume));
    applyGain();
  }

  @Override
  public void onAudioSessionIdChanged(int audioSessionId) {
    if (audioSessionId == sessionId) return;
    releaseEnhancer();
    applyGain();
  }

  private void applyGain() {
    if (released) return;
    int gainMb = volume > 1.0 ? (int) Math.round(2000.0 * Math.log10(volume)) : 0;
    if (gainMb <= 0) {
      if (enhancer != null) {
        try {
          enhancer.setTargetGain(0);
          enhancer.setEnabled(false);
        } catch (RuntimeException e) {
          Log.w(TAG, "Failed to disable loudness enhancer", e);
          releaseEnhancer();
        }
      }
      return;
    }
    try {
      int currentSession = exoPlayer.getAudioSessionId();
      if (currentSession == C.AUDIO_SESSION_ID_UNSET) return;
      if (enhancer == null || currentSession != sessionId) {
        releaseEnhancer();
        enhancer = new LoudnessEnhancer(currentSession);
        sessionId = currentSession;
      }
      enhancer.setTargetGain(gainMb);
      enhancer.setEnabled(true);
    } catch (RuntimeException e) {
      // Some devices do not expose the effect. Playback continues at 100%.
      Log.w(TAG, "Loudness enhancer unavailable", e);
      releaseEnhancer();
    }
  }

  private void releaseEnhancer() {
    if (enhancer != null) {
      try {
        enhancer.release();
      } catch (RuntimeException ignored) {
        // Already released by the system.
      }
    }
    enhancer = null;
    sessionId = C.AUDIO_SESSION_ID_UNSET;
  }

  void release() {
    released = true;
    exoPlayer.removeListener(this);
    releaseEnhancer();
  }
}
