import 'dart:convert';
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
  static const _permissions = MethodChannel('com.studyshield.app/permissions');

  static void setRouteHandler(void Function(String route) cb) {
    _c.setMethodCallHandler((call) async {
      if (call.method == 'openRoute') cb(call.arguments as String);
      return null;
    });
  }

  /// Opens a upi:// / intent:// / other app link in the matching app (false when no app can handle it).
  static Future<bool> openExternal(String url) async {
    try {
      return await _c.invokeMethod<bool>('openExternal', {'url': url}) ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Stable id of this phone (survives uninstall / reinstall). Empty when unknown.
  static Future<String> getDeviceId() async {
    try {
      return await _c.invokeMethod<String>('getDeviceId') ?? '';
    } catch (_) {
      return '';
    }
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

  /// Small floating video/steps window on top of Android Settings (needs "Display over other apps").
  /// [video] = file name (without .mp4) in android/app/src/main/res/raw. If the file is missing, only the steps are shown.
  static Future<bool> showGuide({required String video, required String title, required List<String> steps}) async {
    try {
      return await _c.invokeMethod<bool>('showGuide', {'video': video, 'title': title, 'steps': steps}) ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> hideGuide() async {
    try {
      await _c.invokeMethod('hideGuide');
    } catch (_) {}
  }

  static Future<bool> startBlocking({required int endTimeMs, required bool strict}) async =>
      await _c.invokeMethod<bool>('startBlocking', {'endTime': endTimeMs, 'strict': strict}) ?? false;

  static Future<void> keepScreenOn(bool on) => _c.invokeMethod('keepScreenOn', {'on': on});

  /// force=true is used only on natural completion / emergency unlock.
  static Future<bool> stopBlocking({bool force = false}) async => await _c.invokeMethod<bool>('stopBlocking', {'force': force}) ?? false;
  static Future<bool> isBlockingActive() async => await _c.invokeMethod<bool>('isBlockingActive') ?? false;
  static Future<String> getForegroundApp() async => await _c.invokeMethod<String>('getForegroundApp') ?? '';
  static Future<void> setStrictLock(bool on) => _c.invokeMethod('setStrictLock', {'on': on});
  static Future<bool> isStrictLockOn() async => await _c.invokeMethod<bool>('isStrictLockOn') ?? false;
  static Future<bool> checkPermission(String type) async =>
      await _permissions.invokeMethod<bool>('checkPermission', {'type': type}) ?? false;
  static Future<bool> openPermission(String type) async =>
      await _permissions.invokeMethod<bool>('openPermission', {'type': type}) ?? false;
  static Future<void> setOemAutostartEnabled(bool enabled) =>
      _permissions.invokeMethod('setOemAutostartEnabled', {'enabled': enabled});

  static Future<void> saveConfig(Map<String, dynamic> bl, {bool blockSplit = false, bool blockFloating = false}) async {
    final extra = Map<String, dynamic>.from(bl['extra'] ?? {});
    final apps = (bl['apps'] as List).map((a) => Map<String, dynamic>.from(a)).toList();
    try {
      await _c.invokeMethod('saveConfig', {
        'blocked': apps.where((a) => a['limitOnly'] != true).map((a) => a['packageName']).toList(),
        'limits': {for (final a in apps) if ((a['limitMinutes'] ?? 0) > 0) a['packageName']: a['limitMinutes']},
        'notifApps': List<String>.from(extra['notificationApps'] ?? []),
        'notificationBlock': bl['notificationBlock'] == true,
        'reelsBlock': bl['reelsBlock'] == true,
        'reels': Map<String, dynamic>.from(extra['reels'] ?? {}),
        'websites': List<String>.from(extra['websites'] ?? []),
        'websiteBlock': bl['websiteBlock'] == true,
        'strictWebsite': extra['strictWebsite'] == true,
        'blockSplit': blockSplit,
        'blockFloating': blockFloating,
      });
    } catch (_) {}
  }

  /// True when the app was installed from a file (not Google Play): Android then restricts Accessibility.
  static Future<bool> isSideloaded() async {
    try {
      return await _c.invokeMethod<bool>('isSideloaded') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Today's foreground minutes per package (needs Usage Access).
  static Future<Map<String, int>> getUsageToday() async {
    try {
      final m = await _c.invokeMethod<Map>('getUsageToday') ?? {};
      return {for (final e in m.entries) '${e.key}': (e.value as num).toInt()};
    } catch (_) {
      return {};
    }
  }

  static Future<void> updateWidget(int todaySec, int goalSec) async {
    try {
      await _c.invokeMethod('updateWidget', {'today': todaySec, 'goal': goalSec});
    } catch (_) {}
  }

  /// Opens the system "add widget" prompt. False if the launcher does not support pinning.
  static Future<bool> addWidget() async {
    try {
      return await _c.invokeMethod<bool>('addWidget') ?? false;
    } catch (_) {
      return false;
    }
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
  static Future<List<Map<String, dynamic>>> peekBlockedLog() async {
    try {
      final s = await _c.invokeMethod<String>('peekBlockedLog', {'limit': 100}) ?? '[]';
      return (jsonDecode(s) as List).map((e) => Map<String, dynamic>.from(e)).toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> acknowledgeBlockedLog(List<String> ids) async {
    if (ids.isEmpty) return;
    await _c.invokeMethod('ackBlockedLog', {'ids': ids});
  }

  static Future<void> saveSchedules(List<Map<String, dynamic>> s) async {
    try {
      await _c.invokeMethod('saveSchedules', {'json': jsonEncode(s)});
    } catch (_) {}
  }
}
