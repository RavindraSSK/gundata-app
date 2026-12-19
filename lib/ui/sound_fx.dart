import 'package:audioplayers/audioplayers.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Game sound effects. Never throws: a sound failing must not break a round.
class SoundFx {
  /// Tests turn this off (no audio plugin there).
  static bool enabled = true;

  /// The player's on/off choice, saved on the phone.
  static bool muted = false;

  static final Map<String, AudioPlayer> _players = {};

  static Future<void> loadSetting() async {
    try {
      muted = (await SharedPreferences.getInstance()).getBool('muted') ?? false;
    } catch (_) {}
  }

  static Future<void> setMuted(bool value) async {
    muted = value;
    try {
      (await SharedPreferences.getInstance()).setBool('muted', value);
    } catch (_) {}
  }

  static void _play(String name, {double volume = 1.0}) {
    if (!enabled || muted) return;
    () async {
      try {
        final p = _players.putIfAbsent(name, () {
          final player = AudioPlayer();
          player.setReleaseMode(ReleaseMode.stop);
          return player;
        });
        await p.stop();
        await p.setVolume(volume);
        await p.play(AssetSource('sounds/$name.wav'));
      } catch (_) {
        // ignore — sound is a nice-to-have
      }
    }();
  }

  static void roll() => _play('dice_roll', volume: 0.9);
  static void land() => _play('dice_land', volume: 0.7);
  static void chip() => _play('chip', volume: 0.6);
  static void coin() => _play('coin', volume: 0.8);
  static void win() => _play('win');
  static void jackpot() => _play('jackpot');
  static void lose() => _play('lose', volume: 0.6);
  static void heartbeat() => _play('heartbeat', volume: 1.0);
}
