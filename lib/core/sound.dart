import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

/// Short effects and one looping track. Sound is never worth failing over, so
/// playback errors are only logged.
abstract final class Sound {
  static bool _enabled = true;
  static String? _track;
  static final _music = AudioPlayer();
  static final _effects = <String, AudioPlayer>{};

  static Future<void> init() async {
    // Mix with whatever else is playing instead of taking audio focus.
    await AudioPlayer.global.setAudioContext(
      AudioContextConfig(focus: AudioContextConfigFocus.mixWithOthers).build(),
    );
    await _music.setReleaseMode(ReleaseMode.loop);
    await _music.setVolume(0.45);
  }

  static void _guard(Future<void> Function() action) {
    action().catchError((Object e) => debugPrint('sound failed: $e'));
  }

  static void setEnabled(bool on) {
    _enabled = on;
    on ? resume() : pause();
  }

  static void play(String name) {
    if (!_enabled) return;
    final player = _effects[name] ??= AudioPlayer();
    _guard(() async {
      await player.stop();
      await player.play(AssetSource('sfx/$name.wav'));
    });
  }

  /// Starts a track and keeps it looping until [stopMusic].
  static void playMusic(String name) {
    _track = name;
    if (_enabled) resume();
  }

  static void stopMusic() {
    _track = null;
    _guard(_music.stop);
  }

  /// For when the app goes to the background.
  static void pause() => _guard(_music.pause);

  static void resume() {
    final track = _track;
    if (!_enabled || track == null) return;
    _guard(() => _music.play(AssetSource('sfx/$track.wav')));
  }
}
