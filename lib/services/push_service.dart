import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import '../core/config/app_config.dart';
import '../core/data/repository.dart';
import 'notification_service.dart';

/// Firebase Cloud Messaging. Needs android/app/google-services.json (see README). Skipped in mock mode.
class PushService {
  static bool _ready = false;

  static Future<void> init() async {
    if (USE_MOCK_API) return;
    try {
      await Firebase.initializeApp();
      _ready = true;
      FirebaseMessaging.onMessage.listen((m) {
        final n = m.notification;
        if (n != null) NotificationService.show(n.title ?? 'StudyShield', n.body ?? '');
      });
    } catch (_) {
      _ready = false;
    }
  }

  static Future<void> registerToken(Repository repo) async {
    if (!_ready) return;
    try {
      await FirebaseMessaging.instance.requestPermission();
      final t = await FirebaseMessaging.instance.getToken();
      if (t != null) await repo.registerFcm(t);
      FirebaseMessaging.instance.onTokenRefresh.listen((n) => repo.registerFcm(n));
    } catch (_) {}
  }
}
