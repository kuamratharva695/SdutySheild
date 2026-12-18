import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../../services/blocker_service.dart';
import '../network/api_service.dart';
import '../network/endpoints.dart';
import 'local_db.dart';

Map<String, dynamic> defaultBlocklist() => {
      'apps': [],
      'reelsBlock': false,
      'websiteBlock': false,
      'notificationBlock': false,
      'extra': {
        'reels': {'instagram': false, 'youtube': false, 'snapchat': false, 'facebook': false},
        'websites': [],
        'notificationApps': [],
        'strictWebsite': false,
      },
    };

/// Single data gateway for UI: Repository -> ApiService (+ LocalDb cache).
class Repository {
  final ApiService api;
  final LocalDb db;
  final SharedPreferences prefs;
  Repository(this.api, this.db, this.prefs);

  Map<String, dynamic> _m(dynamic x) => Map<String, dynamic>.from(x as Map);
  List<Map<String, dynamic>> _l(dynamic x) => (x as List).map((e) => _m(e)).toList();

  // ---------- Auth ----------
  Future<Map<String, dynamic>> _auth(dynamic r) async {
    final m = _m(r);
    await prefs.setString('token', m['token']);
    final u = _m(m['user']);
    await db.saveObj('UserProfile', u);
    return u;
  }

  Future<Map<String, dynamic>> login(String email, String password) async => _auth(await api.post(Endpoints.login, {'email': email, 'password': password}));
  Future<Map<String, dynamic>> register(String name, String email, String password) async => _auth(await api.post(Endpoints.register, {'name': name, 'email': email, 'password': password}));
  Future<Map<String, dynamic>> google(String idToken) async => _auth(await api.post(Endpoints.google, {'idToken': idToken}));

  /// "Skip & continue": anonymous account tied to this phone (name "Hero").
  /// [restoreOnly] = only log in if a guest account of this phone already exists (used right after a reinstall); never creates one.
  Future<Map<String, dynamic>> guest({bool restoreOnly = false}) async {
    var id = prefs.getString('device_id');
    if (id == null) {
      // New install: use the phone's own stable id, so after uninstall + reinstall the same guest account is found again.
      final native = await Blocker.getDeviceId();
      if (native.length >= 8) {
        id = 'a${native.replaceAll(RegExp(r'[^A-Za-z0-9]'), '')}x';
      } else {
        final r = DateTime.now().microsecondsSinceEpoch.toRadixString(36) + (DateTime.now().hashCode ^ identityHashCode(this)).toRadixString(36);
        id = 'd${r}x${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}';
      }
      await prefs.setString('device_id', id);
    }
    return _auth(await api.post(Endpoints.guest, {'deviceId': id, if (restoreOnly) 'restoreOnly': true}));
  }

  Future<Map<String, dynamic>> me() async {
    try {
      final u = _m(_m(await api.get(Endpoints.me))['user']);
      await db.saveObj('UserProfile', u);
      return u;
    } catch (e) {
      final cached = db.obj('UserProfile');
      if (prefs.getString('token') != null && cached != null) return cached;
      rethrow;
    }
  }

  Future<Map<String, dynamic>> updateProfile(String name, String photo) async {
    final u = _m(_m(await api.put(Endpoints.profile, {'name': name, 'photo': photo}))['user']);
    await db.saveObj('UserProfile', u);
    return u;
  }

  Future<void> logout() async {
    await prefs.remove('token');
    await db.clearAll();
  }

  Future<void> deleteAccount() async {
    await api.delete(Endpoints.deleteUser);
    await logout();
  }

  // ---------- Focus ----------
  Future<String> startFocus({required String mode, required int duration, int? durationSeconds, required bool strictLock, required List<String> blockedApps}) async {
    final r = _m(await api.post(Endpoints.focusStart, {'mode': mode, 'duration': duration, if (durationSeconds != null && durationSeconds < 3600) 'durationSeconds': durationSeconds, 'strictLock': strictLock, 'blockedApps': blockedApps}));
    final id = r['sessionId'].toString();
    await db.upsert('FocusSession', {
      'id': id, 'mode': mode, 'duration': duration, 'strictLock': strictLock, 'focusSeconds': 0, 'emergencyUnlock': false,
      'endTime': DateTime.now().add(Duration(minutes: duration)).toIso8601String(), 'createdAt': DateTime.now().toIso8601String()
    });
    return id;
  }

  Future<void> endFocus(String sessionId, int seconds, {bool emergency = false}) async {
    await db.upsert('FocusSession', {'id': sessionId, 'focusSeconds': seconds, 'emergencyUnlock': emergency});
    if (emergency) {
      final s = db.obj('Streak') ?? {};
      await db.saveObj('Streak', {...s, 'penalty': ((s['penalty'] ?? 0) as int) + 1});
    }
    await api.post(Endpoints.focusEnd, {'sessionId': sessionId, 'totalFocusSeconds': seconds, 'emergencyUnlock': emergency});
  }

  Future<List<Map<String, dynamic>>> history(int days) async {
    final r = await api.get(Endpoints.focusHistory, query: {'days': days});
    return _l(r);
  }

  Future<Map<String, dynamic>> stats() async {
    try {
      final s = _m(await api.get(Endpoints.focusStats));
      await db.saveObj('Streak', {...(db.obj('Streak') ?? {}), 'streak': s['streak'], 'updatedAt': DateTime.now().toIso8601String()});
      return s;
    } catch (e) {
      final c = db.obj('Streak');
      if (c == null) rethrow;
      return {'today': 0, 'week': 0, 'total': 0, 'streak': c['streak'] ?? 0};
    }
  }

  // ---------- Blocklist ----------
  Map<String, dynamic> _norm(Map<String, dynamic> b) {
    final d = defaultBlocklist();
    final ex = Map<String, dynamic>.from((b['extra'] as Map?) ?? {});
    final dx = d['extra'] as Map<String, dynamic>;
    return {
      'apps': b['apps'] ?? [],
      'reelsBlock': b['reelsBlock'] == true,
      'websiteBlock': b['websiteBlock'] == true,
      'notificationBlock': b['notificationBlock'] == true,
      'extra': {
        'reels': {...(dx['reels'] as Map), ...Map<String, dynamic>.from((ex['reels'] as Map?) ?? {})},
        'websites': ex['websites'] ?? [],
        'notificationApps': ex['notificationApps'] ?? [],
        'strictWebsite': ex['strictWebsite'] == true,
      },
    };
  }

  Future<Map<String, dynamic>> getBlocklist() async {
    try {
      final b = _norm(_m(await api.get(Endpoints.blocklistGet)));
      await db.saveList('BlockedApp', _l(b['apps']));
      return b;
    } catch (e) {
      final raw = prefs.getString('blocklist_cache');
      if (raw != null) return _norm(Map<String, dynamic>.from(jsonDecode(raw)));
      rethrow;
    }
  }

  Future<Map<String, dynamic>> saveBlocklist(Map<String, dynamic> b) async {
    final saved = _norm(_m(await api.post(Endpoints.blocklistSave, b)));
    await prefs.setString('blocklist_cache', jsonEncode(saved));
    await db.saveList('BlockedApp', _l(saved['apps']));
    return saved;
  }

  // ---------- Schedules ----------
  Future<List<Map<String, dynamic>>> schedules() async {
    try {
      final l = _l(await api.get(Endpoints.scheduleList));
      await db.saveList('Schedule', l);
      return l;
    } catch (e) {
      final c = db.list('Schedule');
      if (c.isEmpty) rethrow;
      return c;
    }
  }

  Future<void> createSchedule(Map<String, dynamic> s) async => api.post(Endpoints.scheduleCreate, s);
  Future<void> deleteSchedule(String id) async => api.delete(Endpoints.scheduleDelete(id));

  // ---------- Rooms ----------
  Future<List<Map<String, dynamic>>> rooms() async => _l(await api.get(Endpoints.rooms));
  Future<Map<String, dynamic>> createRoom(String name, int duration) async => _m(await api.post(Endpoints.roomCreate, {'name': name, 'duration': duration}));
  Future<Map<String, dynamic>> joinRoom(String id) async => _m(await api.post(Endpoints.roomJoin, {'roomId': id}));
  Future<void> leaveRoom(String id) async => api.post(Endpoints.roomLeave, {'roomId': id});
  Future<List<Map<String, dynamic>>> leaderboard(String filter) async => _l(await api.get(Endpoints.leaderboard, query: {'filter': filter}));

  // ---------- Onboarding / settings / strict lock / blocked log / achievements / gift ----------
  Future<Map<String, dynamic>> saveOnboarding(Map<String, dynamic> part) async => _m(await api.post(Endpoints.onboardingSave, part));
  Future<Map<String, dynamic>> getOnboarding() async => _m(await api.get(Endpoints.onboarding));
  Future<Map<String, dynamic>> getSettings() async => _m(await api.get(Endpoints.settings));
  Future<Map<String, dynamic>> saveSettings(Map<String, dynamic> s) async => _m(await api.put(Endpoints.settings, s));
  Future<void> strictOn(String sessionId) async => api.post(Endpoints.strictOn, {'sessionId': sessionId});
  Future<void> strictOff({String? sessionId, bool emergency = false}) async => api.post(Endpoints.strictOff, {if (sessionId != null) 'sessionId': sessionId, 'emergency': emergency});
  Future<Map<String, dynamic>> strictStatus() async => _m(await api.get(Endpoints.strictStatus));
  Future<void> logBlocked(List<Map<String, dynamic>> events) async {
    if (events.isNotEmpty) await api.post(Endpoints.blockedLog, {'events': events});
  }
  Future<Map<String, dynamic>> achievements() async => _m(await api.get(Endpoints.achievements));
  /// Blocked attempts of the last [days] days: {events, summary:[{appName, count}]}.
  Future<Map<String, dynamic>> blockedLog({int days = 1}) async => _m(await api.get(Endpoints.blockedLog, query: {'days': '$days'}));
  Future<Map<String, dynamic>> claimGift() async => _m(await api.post(Endpoints.giftClaim));
  Future<Map<String, dynamic>> giftStatus() async => _m(await api.get(Endpoints.giftStatus));
  Future<List<Map<String, dynamic>>> catalog() async => _l(await api.get(Endpoints.catalog));
  Future<Map<String, dynamic>> cancelSubscription() async => _m(await api.post(Endpoints.subCancel));

  // ---------- Subscription ----------
  Future<Map<String, dynamic>> createOrder(String plan, {String gateway = 'cashfree', String? phone}) async =>
      _m(await api.post(Endpoints.subCreateOrder, {'plan': plan, 'gateway': gateway, if (phone != null) 'phone': phone}));
  Future<void> registerFcm(String token) async => api.put(Endpoints.fcmToken, {'token': token});
  Future<Map<String, dynamic>> verifyPayment(Map<String, dynamic> d) async => _m(await api.post(Endpoints.subVerify, d));
  Future<Map<String, dynamic>> subscriptionStatus() async => _m(await api.get(Endpoints.subStatus));

  /// Permissions the user already allowed (saved on the server, so the same Gmail is not asked again).
  Future<void> savePermissions(List<String> granted) async => api.put(Endpoints.permissions, {'granted': granted});
  Future<List<String>> savedPermissions() async => ((_m(await api.get(Endpoints.permissions))['granted'] ?? []) as List).map((e) => '$e').toList();

  /// Redeem code from the admin panel. The server checks it and turns PRO on.
  Future<Map<String, dynamic>> redeemCode(String code) async => _m(await api.post(Endpoints.redeem, {'code': code}));
}
