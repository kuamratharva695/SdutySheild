import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/services.dart';

class AppInfo {
  final String pkg;
  final String name;
  final Uint8List? icon;
  AppInfo(this.pkg, this.name, this.icon);
}

/// Dart <-> Kotlin bridge. Channel: com.studyshield.app/blocker
class Blocker {
  static const _c = MethodChannel('com.studyshield.app/blocker');

  static void setRouteHandler(void Function(String route) cb) {
    _c.setMethodCallHandler((call) async {
      if (call.method == 'openRoute') cb(call.arguments as String);
      return null;
    });
  }

  static Future<String?> getLaunchRoute() async {
    try {
      return await _c.invokeMethod<String>('getLaunchRoute');
    } catch (_) {
      return null;
    }
  }

  static Future<List<AppInfo>> getInstalledApps() async {
    final r = await _c.invokeMethod<List<dynamic>>('getInstalledApps') ?? [];
    return r.map((e) {
      final m = Map<String, dynamic>.from(e as Map);
      final ic = m['icon'] as String?;
      return AppInfo(m['packageName'], m['name'], ic == null || ic.isEmpty ? null : base64Decode(ic));
    }).toList();
  }

  static Future<bool> startBlocking({required int endTimeMs, required bool strict}) async =>
      await _c.invokeMethod<bool>('startBlocking', {'endTime': endTimeMs, 'strict': strict}) ?? false;

  /// force=true is used only on natural completion / emergency unlock.
  static Future<bool> stopBlocking({bool force = false}) async => await _c.invokeMethod<bool>('stopBlocking', {'force': force}) ?? false;
  static Future<bool> isBlockingActive() async => await _c.invokeMethod<bool>('isBlockingActive') ?? false;
  static Future<String> getForegroundApp() async => await _c.invokeMethod<String>('getForegroundApp') ?? '';
  static Future<void> setStrictLock(bool on) => _c.invokeMethod('setStrictLock', {'on': on});
  static Future<bool> isStrictLockOn() async => await _c.invokeMethod<bool>('isStrictLockOn') ?? false;
  static Future<bool> checkPermission(String type) async => await _c.invokeMethod<bool>('checkPermission', {'type': type}) ?? false;
  static Future<void> openPermission(String type) => _c.invokeMethod('openPermission', {'type': type});

  static Future<void> saveConfig(Map<String, dynamic> bl) async {
    final extra = Map<String, dynamic>.from(bl['extra'] ?? {});
    final apps = (bl['apps'] as List).map((a) => Map<String, dynamic>.from(a)).toList();
    try {
      await _c.invokeMethod('saveConfig', {
        'blocked': apps.map((a) => a['packageName']).toList(),
        'limits': {for (final a in apps) if ((a['limitMinutes'] ?? 0) > 0) a['packageName']: a['limitMinutes']},
        'notifApps': List<String>.from(extra['notificationApps'] ?? []),
        'notificationBlock': bl['notificationBlock'] == true,
        'reelsBlock': bl['reelsBlock'] == true,
        'reels': Map<String, dynamic>.from(extra['reels'] ?? {}),
        'websites': List<String>.from(extra['websites'] ?? []),
        'websiteBlock': bl['websiteBlock'] == true,
        'strictWebsite': extra['strictWebsite'] == true,
      });
    } catch (_) {}
  }

  /// Opens the Instagram Story editor with [imagePath] as a sticker. Returns false if Instagram/App ID is missing.
  static Future<bool> shareInstagramStory(String imagePath, String appId) async {
    try {
      return await _c.invokeMethod<bool>('shareInstagramStory', {'path': imagePath, 'appId': appId}) ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Blocked-app events queued natively (for the backend blocked-log).
  static Future<List<Map<String, dynamic>>> drainBlockedLog() async {
    try {
      final s = await _c.invokeMethod<String>('drainBlockedLog') ?? '[]';
      return (jsonDecode(s) as List).map((e) => Map<String, dynamic>.from(e)).toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> saveSchedules(List<Map<String, dynamic>> s) async {
    try {
      await _c.invokeMethod('saveSchedules', {'json': jsonEncode(s)});
    } catch (_) {}
  }
}
