import 'package:flutter_tts/flutter_tts.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Spoken guidance (text-to-speech). Can be muted from the speaker icon; choice is remembered.
class Voice {
  static final FlutterTts _t = FlutterTts();
  static bool enabled = true, _ready = false;
  static SharedPreferences? _p;

  static Future<void> init(SharedPreferences p) async {
    _p = p;
    enabled = p.getBool('voice') ?? true;
    try {
      await _t.setLanguage('en-IN');
      await _t.setSpeechRate(.45);
      await _t.setPitch(1.05);
      _ready = true;
    } catch (_) {}
  }

  static Object? _owner;

  static Future<void> speak(String s, [Object? owner]) async {
    _owner = owner;
    if (!enabled || !_ready) return;
    try {
      await _t.stop();
      await _t.speak(s);
    } catch (_) {}
  }

  /// Stops speech only if [owner] is the one currently speaking (so a new screen's voice is not cut off).
  static Future<void> stopFor(Object owner) async {
    if (identical(_owner, owner)) await stop();
  }

  static Future<void> stop() async {
    try {
      await _t.stop();
    } catch (_) {}
  }

  static Future<void> setEnabled(bool v) async {
    enabled = v;
    await _p?.setBool('voice', v);
    if (!v) await stop();
  }
}
