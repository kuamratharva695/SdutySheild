import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

/// Local persistence with 5 collections: FocusSession, BlockedApp, Schedule, UserProfile, Streak.
class LocalDb {
  final SharedPreferences p;
  LocalDb(this.p);

  List<Map<String, dynamic>> list(String c) {
    final s = p.getString('db_$c');
    if (s == null) return [];
    return (jsonDecode(s) as List).map((e) => Map<String, dynamic>.from(e)).toList();
  }

  Future<void> saveList(String c, List<Map<String, dynamic>> l) => p.setString('db_$c', jsonEncode(l));

  Future<void> upsert(String c, Map<String, dynamic> item) async {
    final l = list(c);
    final i = l.indexWhere((e) => e['id'] == item['id']);
    if (i >= 0) {
      l[i] = {...l[i], ...item};
    } else {
      l.add(item);
    }
    await saveList(c, l);
  }

  Map<String, dynamic>? obj(String c) {
    final s = p.getString('db_$c');
    return s == null ? null : Map<String, dynamic>.from(jsonDecode(s));
  }

  Future<void> saveObj(String c, Map<String, dynamic>? o) => o == null ? p.remove('db_$c') : p.setString('db_$c', jsonEncode(o));

  Future<void> clearAll() async {
    for (final c in ['FocusSession', 'BlockedApp', 'Schedule', 'UserProfile', 'Streak']) {
      await p.remove('db_$c');
    }
    await p.remove('timer');
  }
}
