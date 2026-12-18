import 'dart:convert';
import 'dart:math';
import 'package:shared_preferences/shared_preferences.dart';
import 'api_service.dart';

/// Mock backend: SAME URLs, request JSON and response JSON as the real Node.js API.
class MockApiService implements ApiService {
  final SharedPreferences _p;
  late Map<String, dynamic> _db;
  MockApiService(this._p) {
    final raw = _p.getString('mock_db');
    _db = raw != null
        ? jsonDecode(raw) as Map<String, dynamic>
        : {'users': <String, dynamic>{}, 'sessions': [], 'blocklists': <String, dynamic>{}, 'schedules': [], 'rooms': [], 'subs': <String, dynamic>{}, 'seq': 1};
    if ((_db['rooms'] as List).isEmpty) {
      final now = DateTime.now().toIso8601String();
      for (final r in [
        ['Board Exam Grind', 120, 14],
        ['Deep Work Club', 60, 9],
        ['NEET/JEE Marathon', 180, 31],
      ]) {
        (_db['rooms'] as List).add({'id': _id('room'), 'name': r[0], 'creatorId': 'seed', 'isLive': true, 'duration': r[1], 'startedAt': now, 'members': r[2], 'memberIds': <String>[], 'totalFocus': (r[2] as int) * 3600, 'createdAt': now});
      }
      _save();
    }
  }

  void _save() => _p.setString('mock_db', jsonEncode(_db));
  String _id(String pre) {
    final n = (_db['seq'] as int) + 1;
    _db['seq'] = n;
    return '${pre}_${DateTime.now().millisecondsSinceEpoch}_$n';
  }

  String _uid() {
    final t = _p.getString('token');
    if (t == null || !t.startsWith('mock.')) throw ApiException('Unauthorized', 401);
    final id = t.substring(5);
    if (!(_db['users'] as Map).containsKey(id)) throw ApiException('Unauthorized', 401);
    return id;
  }

  Map<String, dynamic> _user(String id) => Map<String, dynamic>.from((_db['users'] as Map)[id]);
  Map<String, dynamic> _pub(Map u) => {'id': u['id'], 'name': u['name'], 'email': u['email'], 'photo': u['photo'], 'createdAt': u['createdAt']};

  Map<String, dynamic> _authResp(Map<String, dynamic> u) => {'token': 'mock.${u['id']}', 'user': _pub(u)};

  Map<String, dynamic> _createUser(String name, String email) {
    final id = _id('u');
    final u = {'id': id, 'name': name, 'email': email, 'photo': '', 'password': '', 'createdAt': DateTime.now().toIso8601String()};
    (_db['users'] as Map)[id] = u;
    return u;
  }

  List<Map<String, dynamic>> _sessions(String uid) => (_db['sessions'] as List).map((e) => Map<String, dynamic>.from(e)).where((s) => s['userId'] == uid).toList();

  String _day(DateTime d) => '${d.year}-${d.month}-${d.day}';

  Map<String, dynamic> _stats(String uid) {
    final ss = _sessions(uid);
    final now = DateTime.now();
    int today = 0, week = 0, total = 0;
    final days = <String>{};
    final emerg = <String, int>{};
    for (final s in ss) {
      final d = DateTime.parse(s['createdAt']).toLocal();
      final f = (s['focusSeconds'] as num).toInt();
      total += f;
      if (_day(d) == _day(now)) today += f;
      if (now.difference(d).inDays < 7) week += f;
      if (f > 0) days.add(_day(d));
      if (s['emergencyUnlock'] == true) emerg[_day(d)] = (emerg[_day(d)] ?? 0) + 1;
    }
    int streak = 0, penalty = 0;
    var cur = DateTime(now.year, now.month, now.day);
    if (!days.contains(_day(cur))) cur = cur.subtract(const Duration(days: 1));
    while (days.contains(_day(cur))) {
      streak++;
      penalty += emerg[_day(cur)] ?? 0;
      cur = cur.subtract(const Duration(days: 1));
    }
    return {'today': today, 'week': week, 'total': total, 'streak': max(0, streak - penalty)};
  }

  Map<String, dynamic> _subStatus(String uid) {
    final s = (_db['subs'] as Map)[uid];
    if (s == null) return {'isPro': false, 'plan': null, 'expiry': null, 'autoPay': false, 'cancelAnytime': true};
    final exp = s['expiry'] == null ? null : DateTime.parse(s['expiry']);
    final active = exp == null || exp.isAfter(DateTime.now());
    return {'isPro': active, 'plan': s['plan'], 'expiry': s['expiry'], 'autoPay': false, 'cancelAnytime': true, 'status': s['status']};
  }

  Map<String, dynamic> _onb(Map<String, dynamic> o) => {for (final k in ['hear', 'exam', 'distraction', 'screenTime', 'phoneProblems', 'remember', 'studyGoal', 'schedule', 'studyTime']) k: o[k], 'completed': o['completed'] == true};

  Map<String, dynamic> _settings(String id) {
    const d = {'strictLock': false, 'blockApps': true, 'blockNotifications': false, 'studySchedule': false, 'youtubeStudyMode': false, 'internetProtection': false, 'uninstallProtection': false, 'sound': true, 'blockSplitScreen': false, 'blockFloatingWindow': false};
    return {...d, ...Map<String, dynamic>.from(((_db['settings'] ??= <String, dynamic>{}) as Map)[id] ?? {})};
  }

  Map<String, dynamic> _lock(String id) {
    final l = ((_db['strict'] ??= <String, dynamic>{}) as Map)[id];
    if (l == null || l['active'] != true) return {'active': false, 'endsAt': null, 'remainingSeconds': 0};
    final rem = DateTime.parse(l['endsAt']).difference(DateTime.now()).inSeconds;
    if (rem <= 0) {
      l['active'] = false;
      _save();
      return {'active': false, 'endsAt': null, 'remainingSeconds': 0};
    }
    return {'active': true, 'endsAt': l['endsAt'], 'remainingSeconds': rem, 'sessionId': l['sessionId']};
  }

  Map<String, dynamic> _ach(String uid) {
    final st = _stats(uid);
    final ss = _sessions(uid).where((s) => s['mode'] != 'stopwatch' && (s['duration'] as num) > 0 && (s['focusSeconds'] as num) > 0).toList();
    final planned = ss.fold<int>(0, (a, s) => a + (s['duration'] as num).toInt() * 60);
    final done = ss.fold<int>(0, (a, s) => a + min((s['focusSeconds'] as num).toInt(), (s['duration'] as num).toInt() * 60));
    final score = planned == 0 ? null : min(100, (100 * done / planned).round());
    final all = _sessions(uid);
    final today = _day(DateTime.now());
    final latest = all.where((s) => (s['focusSeconds'] as num) > 0).toList()..sort((a, b) => b['createdAt'].compareTo(a['createdAt']));
    final first = all.any((s) => (s['focusSeconds'] as num) >= 1800);
    final ms = [
      {'key': 'first_focus', 'title': 'First Focus', 'subtitle': '30 Minutes Completed', 'hint': 'Study 30 minutes in one session', 'unlocked': first},
      {'key': 'streak_7', 'title': '7 Day Streak', 'subtitle': 'Unlocked', 'hint': 'Study at least 1 minute a day, 7 days in a row', 'unlocked': (st['streak'] as int) >= 7},
      {'key': 'no_distraction', 'title': 'No Distraction Master', 'subtitle': '100% Focus Score', 'hint': 'Finish 3 timers at 100% without Emergency Unlock', 'unlocked': score == 100 && ss.where((s) => s['emergencyUnlock'] != true).length >= 3},
    ];
    return {
      'streak': st['streak'], 'totalFocusSeconds': st['total'], 'focusScore': score, 'milestones': ms, 'milestoneCount': ms.where((m) => m['unlocked'] == true).length,
      'todayBlocks': all.where((s) => _day(DateTime.parse(s['createdAt']).toLocal()) == today && (s['focusSeconds'] as num) > 0).length,
      'latestMinutes': latest.isEmpty ? 0 : (latest.first['focusSeconds'] as num).toInt() ~/ 60,
      'latestSeconds': latest.isEmpty ? 0 : (latest.first['focusSeconds'] as num).toInt(),
      'todaySeconds': st['today'], 'weekSeconds': st['week'], 'sessionsCount': all.where((s) => (s['focusSeconds'] as num) >= 60).length,
      'longestSessionSeconds': all.fold<int>(0, (m, s) => max(m, (s['focusSeconds'] as num).toInt())),
      'firstSessionAt': () {
        final c = all.where((s) => (s['focusSeconds'] as num) >= 60).toList()..sort((a, b) => a['createdAt'].compareTo(b['createdAt']));
        return c.isEmpty ? null : c.first['createdAt'];
      }(),
      'streakCountedToday': all.any((s) => _day(DateTime.parse(s['createdAt']).toLocal()) == today && (s['focusSeconds'] as num) >= 60),
    };
  }

  List<Map<String, dynamic>> _rooms(String uid) {
    final now = DateTime.now();
    final out = <Map<String, dynamic>>[];
    for (final r in (_db['rooms'] as List)) {
      final room = r as Map<String, dynamic>;
      final start = DateTime.parse(room['startedAt']);
      if (now.isAfter(start.add(Duration(minutes: room['duration'] as int)))) {
        if (room['creatorId'] == 'seed') {
          room['startedAt'] = now.toIso8601String();
        } else {
          room['isLive'] = false;
        }
      }
      if (room['isLive'] == true) {
        final ids = List<String>.from(room['memberIds']);
        out.add({'id': room['id'], 'name': room['name'], 'members': (room['members'] as int), 'totalFocus': room['totalFocus'], 'duration': room['duration'], 'startedAt': room['startedAt'], 'joined': ids.contains(uid)});
      }
    }
    _save();
    return out;
  }

  Map<String, dynamic> _room(String id, String uid) => _rooms(uid).firstWhere((r) => r['id'] == id, orElse: () => throw ApiException('Room not found or ended', 404));

  List<Map<String, dynamic>> _board(String uid, String filter) {
    const names = ['Aarav', 'Diya', 'Vivaan', 'Ananya', 'Reyansh', 'Ishita', 'Kabir', 'Meera', 'Arjun', 'Saanvi'];
    final rnd = Random(7);
    final list = <Map<String, dynamic>>[];
    for (var i = 0; i < 49; i++) {
      var t = 40 * 3600 + rnd.nextInt(400) * 3600;
      if (filter == 'weekly') t = (t / 12).round();
      list.add({'userId': 'seed_$i', 'name': '${names[i % 10]} ${String.fromCharCode(65 + i % 26)}.', 'photo': '', 'totalFocus': t});
    }
    final st = _stats(uid);
    final u = _user(uid);
    list.add({'userId': uid, 'name': u['name'], 'photo': u['photo'], 'totalFocus': filter == 'weekly' ? st['week'] : st['total']});
    list.sort((a, b) => (b['totalFocus'] as int).compareTo(a['totalFocus'] as int));
    for (var i = 0; i < list.length; i++) {
      list[i]['rank'] = i + 1;
    }
    return list.take(50).toList();
  }

  Future<dynamic> _h(String m, String path, Map? b0, Map? q) async {
    await Future.delayed(const Duration(milliseconds: 250));
    final Map b = b0 ?? {};
    if (m == 'DELETE' && path.startsWith('/schedule/')) {
      _uid();
      final id = path.substring('/schedule/'.length);
      (_db['schedules'] as List).removeWhere((s) => s['id'] == id);
      _save();
      return {'success': true};
    }
    switch ('$m $path') {
      case 'POST /auth/register': {
        final email = (b['email'] ?? '').toString().toLowerCase();
        if ((b['name'] ?? '').toString().isEmpty || !email.contains('@') || (b['password'] ?? '').toString().length < 6) {
          throw ApiException('Name, valid email and password (min 6 chars) required', 400);
        }
        if ((_db['users'] as Map).values.any((u) => u['email'] == email)) throw ApiException('Email already registered', 409);
        final u = _createUser(b['name'], email);
        u['password'] = base64Encode(utf8.encode(b['password']));
        _save();
        return _authResp(u);
      }
      case 'POST /auth/login': {
        final email = (b['email'] ?? '').toString().toLowerCase();
        final found = (_db['users'] as Map).values.cast<Map<String, dynamic>>().where((u) => u['email'] == email && u['password'] == base64Encode(utf8.encode((b['password'] ?? '').toString())));
        if (found.isEmpty) throw ApiException('Invalid email or password', 401);
        return _authResp(found.first);
      }
      case 'POST /auth/google': {
        if ((b['idToken'] ?? '').toString().isEmpty) throw ApiException('idToken required', 400);
        const email = 'google.user@studyshield.app';
        final ex = (_db['users'] as Map).values.cast<Map<String, dynamic>>().where((u) => u['email'] == email);
        final u = ex.isNotEmpty ? ex.first : _createUser('Google User', email);
        _save();
        return _authResp(u);
      }
      case 'POST /auth/guest': {
        final did = '${b['deviceId'] ?? ''}';
        if (did.length < 10) throw ApiException('deviceId required', 400);
        final email = 'guest_$did@guest.studylock.app';
        final ex = (_db['users'] as Map).values.cast<Map<String, dynamic>>().where((u) => u['email'] == email);
        final u = ex.isNotEmpty ? ex.first : _createUser('Hero', email);
        _save();
        return _authResp(u);
      }
      case 'GET /auth/me':
      case 'GET /user/profile': {
        return {'user': _pub(_user(_uid()))};
      }
      case 'PUT /user/profile': {
        final id = _uid();
        final u = (_db['users'] as Map)[id] as Map;
        if ((b['name'] ?? '').toString().trim().isNotEmpty) u['name'] = b['name'];
        if (b['photo'] != null) u['photo'] = b['photo'];
        _save();
        return {'user': _pub(u)};
      }
      case 'PUT /user/fcm-token': {
        _uid();
        return {'success': true};
      }
      case 'DELETE /user': {
        final id = _uid();
        (_db['users'] as Map).remove(id);
        (_db['sessions'] as List).removeWhere((s) => s['userId'] == id);
        (_db['schedules'] as List).removeWhere((s) => s['userId'] == id);
        (_db['blocklists'] as Map).remove(id);
        (_db['subs'] as Map).remove(id);
        _save();
        return {'success': true};
      }
      case 'POST /focus/start': {
        final id = _uid();
        final s = {'id': _id('fs'), 'userId': id, 'mode': b['mode'] ?? 'timer', 'duration': b['duration'] ?? 0, 'focusSeconds': 0, 'strictLock': b['strictLock'] == true, 'emergencyUnlock': false, 'createdAt': DateTime.now().toIso8601String()};
        (_db['sessions'] as List).add(s);
        _save();
        return {'sessionId': s['id'], 'session': s};
      }
      case 'POST /focus/end': {
        final id = _uid();
        final list = _db['sessions'] as List;
        final s = list.firstWhere((x) => x['id'] == b['sessionId'] && x['userId'] == id, orElse: () => throw ApiException('Session not found', 404));
        s['focusSeconds'] = (b['totalFocusSeconds'] as num?)?.toInt() ?? 0;
        s['emergencyUnlock'] = b['emergencyUnlock'] == true;
        _save();
        return {'session': s, 'streak': _stats(id)['streak']};
      }
      case 'GET /focus/history': {
        final id = _uid();
        final days = int.tryParse('${q?['days'] ?? 7}') ?? 7;
        final since = DateTime.now().subtract(Duration(days: days));
        final ss = _sessions(id).where((s) => DateTime.parse(s['createdAt']).isAfter(since)).toList();
        ss.sort((a, b2) => b2['createdAt'].compareTo(a['createdAt']));
        return ss;
      }
      case 'GET /focus/stats': {
        return _stats(_uid());
      }
      case 'POST /blocklist/save': {
        final id = _uid();
        (_db['blocklists'] as Map)[id] = {'apps': b['apps'] ?? [], 'reelsBlock': b['reelsBlock'] == true, 'websiteBlock': b['websiteBlock'] == true, 'notificationBlock': b['notificationBlock'] == true, 'extra': b['extra'] ?? {}};
        _save();
        return (_db['blocklists'] as Map)[id];
      }
      case 'GET /blocklist/get': {
        final id = _uid();
        return (_db['blocklists'] as Map)[id] ?? {'apps': [], 'reelsBlock': false, 'websiteBlock': false, 'notificationBlock': false, 'extra': {}};
      }
      case 'POST /schedule/create': {
        final id = _uid();
        final s = {'id': _id('sc'), 'userId': id, 'day': b['day'], 'startTime': b['startTime'], 'endTime': b['endTime'], 'repeat': b['repeat'] ?? 'weekly', 'blockedApps': b['blockedApps'] ?? []};
        (_db['schedules'] as List).add(s);
        _save();
        return s;
      }
      case 'GET /schedule/list': {
        final id = _uid();
        return (_db['schedules'] as List).where((s) => s['userId'] == id).toList();
      }
      case 'POST /onboarding/save': {
        final id = _uid();
        final all = (_db['onb'] ??= <String, dynamic>{}) as Map;
        final o = Map<String, dynamic>.from(all[id] ?? {});
        b.forEach((k, v) => o['$k'] = v);
        all[id] = o;
        _save();
        return _onb(o);
      }
      case 'GET /onboarding': {
        final id = _uid();
        return _onb(Map<String, dynamic>.from(((_db['onb'] ??= <String, dynamic>{}) as Map)[id] ?? {}));
      }
      case 'GET /settings': {
        return _settings(_uid());
      }
      case 'PUT /settings': {
        final id = _uid();
        final cur = _settings(id);
        final lock = _lock(id);
        if (lock['active'] == true && (b['strictLock'] == false || b['uninstallProtection'] == false)) throw ApiException('Strict Lock is active. Settings are locked until the timer ends.', 403);
        b.forEach((k, v) {
          if (cur.containsKey(k) && v is bool) cur[k] = v;
        });
        ((_db['settings'] ??= <String, dynamic>{}) as Map)[id] = cur;
        _save();
        return cur;
      }
      case 'POST /strict-lock/on': {
        final id = _uid();
        final s = (_db['sessions'] as List).firstWhere((x) => x['id'] == b['sessionId'] && x['userId'] == id, orElse: () => throw ApiException('Session not found', 404));
        final end = DateTime.parse(s['createdAt']).add(Duration(minutes: (s['duration'] as num).toInt()));
        if (s['mode'] == 'stopwatch' || end.isBefore(DateTime.now())) throw ApiException('Strict Lock needs a running timer session', 400);
        s['strictLock'] = true;
        ((_db['strict'] ??= <String, dynamic>{}) as Map)[id] = {'active': true, 'sessionId': s['id'], 'endsAt': end.toIso8601String()};
        _save();
        return _lock(id);
      }
      case 'POST /strict-lock/off': {
        final id = _uid();
        final l = _lock(id);
        if (l['active'] != true) return {'active': false, 'remainingSeconds': 0, 'emergencyUnlock': false};
        if (b['emergency'] != true) throw ApiException('Strict Lock is ON until ${l['endsAt']}. Only Emergency Unlock is allowed.', 403);
        final raw = ((_db['strict'] as Map)[id]) as Map;
        raw['active'] = false;
        for (final s in (_db['sessions'] as List)) {
          if (s['id'] == raw['sessionId']) s['emergencyUnlock'] = true;
        }
        _save();
        return {'active': false, 'remainingSeconds': 0, 'emergencyUnlock': true};
      }
      case 'GET /strict-lock/status': {
        return _lock(_uid());
      }
      case 'POST /blocked-log': {
        final id = _uid();
        final list = (_db['blog'] ??= []) as List;
        for (final e in (b['events'] as List)) {
          list.add({'userId': id, ...Map<String, dynamic>.from(e)});
        }
        _save();
        return {'success': true, 'saved': (b['events'] as List).length};
      }
      case 'GET /blocked-log': {
        final id = _uid();
        final ev = ((_db['blog'] ??= []) as List).where((e) => e['userId'] == id).toList();
        final m = <String, Map<String, dynamic>>{};
        for (final e in ev) {
          final k = '${e['packageName']}';
          m[k] = {'packageName': k, 'appName': e['appName'] ?? k, 'count': ((m[k]?['count'] ?? 0) as int) + 1};
        }
        final sum = m.values.toList()..sort((a, b) => (b['count'] as int).compareTo(a['count'] as int));
        return {'events': ev, 'summary': sum};
      }
      case 'GET /achievements': {
        return _ach(_uid());
      }
      case 'POST /gift/claim': {
        final id = _uid();
        final g = (_db['gift'] ??= <String, dynamic>{}) as Map;
        final already = g.containsKey(id);
        g[id] = g[id] ?? DateTime.now().toIso8601String();
        _save();
        return {'claimed': true, 'alreadyClaimed': already, 'claimedAt': g[id]};
      }
      case 'GET /gift/status': {
        final id = _uid();
        final g = (_db['gift'] ??= <String, dynamic>{}) as Map;
        return {'claimed': g.containsKey(id), 'claimedAt': g[id]};
      }
      case 'GET /blocklist/catalog': {
        _uid();
        return [
          {'key': 'moj', 'name': 'Moj', 'packageName': 'in.mohalla.video'},
          {'key': 'facebook', 'name': 'Facebook', 'packageName': 'com.facebook.katana'},
          {'key': 'reddit', 'name': 'Reddit', 'packageName': 'com.reddit.frontpage'},
          {'key': 'snapchat', 'name': 'Snapchat', 'packageName': 'com.snapchat.android'},
          {'key': 'youtube', 'name': 'YouTube', 'packageName': 'com.google.android.youtube'},
        ];
      }
      case 'POST /subscription/cancel': {
        final id = _uid();
        final s = (_db['subs'] as Map)[id];
        if (s == null) throw ApiException('No subscription', 404);
        s['status'] = 'cancelled';
        _save();
        return _subStatus(id);
      }
      case 'GET /rooms': {
        return _rooms(_uid());
      }
      case 'POST /rooms/create': {
        final id = _uid();
        if ((b['name'] ?? '').toString().trim().isEmpty) throw ApiException('Room name required', 400);
        final r = {'id': _id('room'), 'name': b['name'], 'creatorId': id, 'isLive': true, 'duration': (b['duration'] as num?)?.toInt() ?? 60, 'startedAt': DateTime.now().toIso8601String(), 'members': 1, 'memberIds': [id], 'totalFocus': 0, 'createdAt': DateTime.now().toIso8601String()};
        (_db['rooms'] as List).add(r);
        _save();
        return _room(r['id'] as String, id);
      }
      case 'POST /rooms/join': {
        final id = _uid();
        final r = (_db['rooms'] as List).firstWhere((x) => x['id'] == b['roomId'], orElse: () => throw ApiException('Room not found', 404));
        final ids = List<String>.from(r['memberIds']);
        if (!ids.contains(id)) {
          ids.add(id);
          r['memberIds'] = ids;
          r['members'] = (r['members'] as int) + 1;
          _save();
        }
        return _room(r['id'], id);
      }
      case 'POST /rooms/leave': {
        final id = _uid();
        final r = (_db['rooms'] as List).firstWhere((x) => x['id'] == b['roomId'], orElse: () => throw ApiException('Room not found', 404));
        final ids = List<String>.from(r['memberIds']);
        if (ids.remove(id)) {
          r['memberIds'] = ids;
          r['members'] = max(0, (r['members'] as int) - 1);
          _save();
        }
        return {'success': true};
      }
      case 'GET /leaderboard': {
        return _board(_uid(), '${q?['filter'] ?? 'global'}');
      }
      case 'POST /subscription/create-order': {
        _uid();
        const prices = {'pro_1month': 1, 'monthly': 99, 'yearly': 999, 'lifetime': 1999};
        final plan = '${b['plan']}';
        if (!prices.containsKey(plan)) throw ApiException('Invalid plan', 400);
        final oid = _id('order');
        return {'orderId': oid, 'txnid': 'TXN${DateTime.now().millisecondsSinceEpoch}', 'amount': prices[plan], 'plan': plan, 'productinfo': 'Study Shield $plan', 'currency': 'INR', 'autoPay': false};
      }
      case 'POST /subscription/verify': {
        final id = _uid();
        if ((b['paymentId'] ?? '').toString().isEmpty || (b['orderId'] ?? '').toString().isEmpty) throw ApiException('paymentId and orderId required', 400);
        final plan = RegExp(r'monthly|yearly|lifetime').firstMatch('${b['plan'] ?? b['orderId']}')?.group(0) ?? (_p.getString('mock_last_plan') ?? 'monthly');
        final days = (plan == 'monthly' || plan == 'pro_1month') ? 30 : plan == 'yearly' ? 365 : null;
        (_db['subs'] as Map)[id] = {'plan': plan, 'expiry': days == null ? null : DateTime.now().add(Duration(days: days)).toIso8601String()};
        _save();
        return {'success': true, ..._subStatus(id)};
      }
      case 'GET /subscription/status': {
        return _subStatus(_uid());
      }
      case 'PUT /user/permissions': {
        final id = _uid();
        ((_db['perms'] ??= <String, dynamic>{}) as Map)[id] = List<dynamic>.from(b['granted'] ?? []);
        _save();
        return {'success': true};
      }
      case 'GET /user/permissions': {
        final id = _uid();
        return {'granted': ((_db['perms'] ??= <String, dynamic>{}) as Map)[id] ?? []};
      }
      case 'POST /redeem/apply': {
        final id = _uid();
        // offline demo only: the code STUDY30 gives 30 days of PRO
        if ('${b['code'] ?? ''}'.trim().toUpperCase() != 'STUDY30') throw ApiException('Invalid code', 404);
        (_db['subs'] as Map)[id] = {'plan': 'redeem', 'expiry': DateTime.now().add(const Duration(days: 30)).toIso8601String()};
        _save();
        return {'success': true, 'days': 30, ..._subStatus(id)};
      }
      case 'POST /notifications/send': {
        _uid();
        return {'success': true, 'sent': 1};
      }
    }
    throw ApiException('Mock route not found: $m $path', 404);
  }

  @override
  Future get(String path, {Map<String, dynamic>? query}) => _h('GET', path, null, query);
  @override
  Future post(String path, [Map<String, dynamic>? body]) {
    if (path == '/subscription/create-order') _p.setString('mock_last_plan', '${body?['plan']}');
    return _h('POST', path, body, null);
  }
  @override
  Future put(String path, [Map<String, dynamic>? body]) => _h('PUT', path, body, null);
  @override
  Future delete(String path) => _h('DELETE', path, null, null);
}
