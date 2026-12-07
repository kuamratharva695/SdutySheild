import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class NotificationService {
  static final _p = FlutterLocalNotificationsPlugin();
  static bool _ok = false;

  static Future<void> init() async {
    try {
      await _p.initialize(const InitializationSettings(android: AndroidInitializationSettings('@drawable/ic_launcher')));
      _ok = true;
    } catch (_) {}
  }

  static Future<void> show(String title, String body) async {
    if (!_ok) return;
    try {
      await _p.show(
        DateTime.now().millisecondsSinceEpoch ~/ 1000,
        title,
        body,
        const NotificationDetails(android: AndroidNotificationDetails('studyshield_events', 'Focus Events', importance: Importance.high, priority: Priority.high)),
      );
    } catch (_) {}
  }
}
