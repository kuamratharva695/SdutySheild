import 'package:audioplayers/audioplayers.dart';
import '../core/config/app_config.dart';

class MusicService {
  static final AudioPlayer _pl = AudioPlayer();

  static Future<void> play(String? id) async {
    await stop();
    if (id == null) return;
    final m = kMusic.where((e) => e['id'] == id);
    if (m.isEmpty) return;
    try {
      await _pl.setReleaseMode(ReleaseMode.loop);
      await _pl.play(AssetSource(m.first['asset']!));
    } catch (_) {}
  }

  static Future<void> stop() async {
    try {
      await _pl.stop();
    } catch (_) {}
  }
}
