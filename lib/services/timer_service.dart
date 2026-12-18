import 'dart:async';
import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/config/app_config.dart';
import '../core/network/api_service.dart';
import '../core/providers.dart';
import 'blocker_service.dart';
import 'music_service.dart';
import 'notification_service.dart';

enum FocusMode { pomodoro, stopwatch, timer }

class TimerState {
  final FocusMode mode;
  final bool strict, running, paused, onBreak, loading;
  final int durationSec; // planned length in seconds (minimum 10)
  final int seconds; // countdown remaining, or stopwatch elapsed
  final int breakSeconds;
  final String? sessionId;
  final String? music;
  const TimerState({
    this.mode = FocusMode.timer, this.durationSec = 1500, this.strict = false, this.running = false, this.paused = false,
    this.onBreak = false, this.loading = false, this.seconds = 0, this.breakSeconds = 0, this.sessionId, this.music,
  });
  TimerState copy({FocusMode? mode, int? durationSec, bool? strict, bool? running, bool? paused, bool? onBreak, bool? loading, int? seconds, int? breakSeconds, String? sessionId, String? music, bool clearMusic = false}) =>
      TimerState(
        mode: mode ?? this.mode, durationSec: durationSec ?? this.durationSec, strict: strict ?? this.strict, running: running ?? this.running,
        paused: paused ?? this.paused, onBreak: onBreak ?? this.onBreak, loading: loading ?? this.loading, seconds: seconds ?? this.seconds,
        breakSeconds: breakSeconds ?? this.breakSeconds, sessionId: sessionId ?? this.sessionId, music: clearMusic ? null : (music ?? this.music),
      );
  int get minutes => (durationSec / 60).ceil();
  bool get locked => running && strict && !paused;
}

final timerProvider = StateNotifierProvider<TimerNotifier, TimerState>((ref) => TimerNotifier(ref));

class TimerNotifier extends StateNotifier<TimerState> {
  final Ref ref;
  Timer? _t;
  DateTime? _endAt, _anchor;
  int _total = 0, _pausedRemaining = 0, _pausedElapsed = 0;
  bool _completing = false;

  TimerNotifier(this.ref) : super(const TimerState()) {
    _restore();
  }

  void setMode(FocusMode m) {
    if (state.running) return;
    state = state.copy(mode: m, durationSec: m == FocusMode.pomodoro ? 1500 : state.durationSec, strict: m == FocusMode.stopwatch ? false : state.strict);
  }

  void setDuration(int sec) => state.running ? null : state = state.copy(durationSec: sec.clamp(10, 43200));
  void setMinutes(int m) => setDuration(m * 60);
  void setStrict(bool v) => state.running ? null : state = state.copy(strict: v);
  /// The sound chosen in Settings (default: rain).
  String _pickedMusic() {
    final m = ref.read(prefsProvider).getString('music');
    return kMusic.any((e) => e['id'] == m) ? m! : 'rain';
  }

  /// Sound switch changed in Settings: stops the music at once when OFF, starts the chosen one when ON (if a session is running).
  void applySound(bool on) {
    if (!on) {
      state = state.copy(clearMusic: true);
      MusicService.stop();
      return;
    }
    final pick = _pickedMusic();
    state = state.copy(music: pick);
    if (state.running && !state.paused) MusicService.play(pick);
  }

  void setMusic(String? id) {
    state = state.copy(music: id, clearMusic: id == null);
    ref.read(prefsProvider).setString('music', id ?? '');
    if (state.running && !state.paused) MusicService.play(id);
  }

  int get _focusSeconds => state.mode == FocusMode.stopwatch ? state.seconds : (_total - state.seconds).clamp(0, _total);

  Future<void> _persist() async {
    final p = ref.read(prefsProvider);
    if (!state.running) {
      await p.remove('timer');
      return;
    }
    await p.setString('timer', jsonEncode({
      'sessionId': state.sessionId, 'mode': state.mode.name, 'durationSec': state.durationSec, 'strict': state.strict, 'total': _total,
      'endMs': _endAt?.millisecondsSinceEpoch, 'anchorMs': _anchor?.millisecondsSinceEpoch, 'paused': state.paused,
      'pausedRemaining': _pausedRemaining, 'pausedElapsed': _pausedElapsed,
    }));
  }

  Future<void> _restore() async {
    final p = ref.read(prefsProvider);
    final mu = p.getString('music');
    if (mu != null && mu.isNotEmpty) state = state.copy(music: mu);
    final raw = p.getString('timer');
    if (raw == null) return;
    final m = jsonDecode(raw) as Map<String, dynamic>;
    final mode = FocusMode.values.firstWhere((e) => e.name == m['mode']);
    _total = m['total'] ?? 0;
    _pausedRemaining = m['pausedRemaining'] ?? 0;
    _pausedElapsed = m['pausedElapsed'] ?? 0;
    if (m['endMs'] != null) _endAt = DateTime.fromMillisecondsSinceEpoch(m['endMs']);
    if (m['anchorMs'] != null) _anchor = DateTime.fromMillisecondsSinceEpoch(m['anchorMs']);
    state = state.copy(mode: mode, durationSec: (m['durationSec'] ?? ((m['minutes'] ?? 25) * 60)) as int, strict: m['strict'], running: true, paused: m['paused'] == true, sessionId: m['sessionId'],
        seconds: m['paused'] == true ? (mode == FocusMode.stopwatch ? _pausedElapsed : _pausedRemaining) : 0);
    if (state.paused) return;
    if (mode != FocusMode.stopwatch && _endAt!.isBefore(DateTime.now())) {
      state = state.copy(seconds: 0);
      await _complete();
      return;
    }
    _tick();
    _startTicker();
    if (state.music != null) MusicService.play(state.music);
  }

  void _startTicker() {
    _t?.cancel();
    _t = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  void _tick() {
    final now = DateTime.now();
    if (state.onBreak) {
      final r = _endAt!.difference(now).inSeconds;
      if (r <= 0) {
        _t?.cancel();
        NotificationService.show('Break over', 'Ready for the next focus session?');
        state = const TimerState().copy(mode: state.mode, durationSec: state.durationSec, music: state.music, clearMusic: state.music == null);
      } else {
        state = state.copy(breakSeconds: r);
      }
      return;
    }
    if (state.mode == FocusMode.stopwatch) {
      state = state.copy(seconds: now.difference(_anchor!).inSeconds);
      return;
    }
    final r = _endAt!.difference(now).inSeconds;
    if (r <= 0) {
      _complete();
    } else {
      state = state.copy(seconds: r);
    }
  }

  Future<String>? _sidFuture; // the server session id, arrives in the background

  /// LOCAL FIRST: the timer, blocking and music start at once. The server is told in the background,
  /// so a slow or sleeping server can never delay "Start Study".
  Future<String?> start() async {
    if (state.running || state.loading) return null;
    if (!await Blocker.checkPermission('accessibility')) return 'NEED_ACCESSIBILITY';
    try {
      final snd = ref.read(settingsProvider).valueOrNull?['sound'] != false;
      state = state.copy(music: snd ? _pickedMusic() : null, clearMusic: !snd); // the sound the user chose in Settings, only when the Sound switch is ON
      final now = DateTime.now();
      _total = state.mode == FocusMode.stopwatch ? 0 : state.durationSec;
      _anchor = state.mode == FocusMode.stopwatch ? now : null;
      _endAt = state.mode == FocusMode.stopwatch ? null : now.add(Duration(seconds: _total));
      state = state.copy(running: true, paused: false, onBreak: false, loading: false, seconds: _total);
      // blocking + timer first
      await Blocker.startBlocking(endTimeMs: _endAt?.millisecondsSinceEpoch ?? 0, strict: state.strict);
      _startTicker();
      MusicService.play(state.music);
      await _persist();
      // everything slow runs in the background
      final bl = ref.read(blocklistProvider).valueOrNull; // null = not loaded yet: the phone keeps the config it already has
      if (bl != null) syncNativeWith(ref.read(settingsProvider).valueOrNull, bl);
      _sidFuture = _registerSession();
      return null;
    } catch (e) {
      state = state.copy(loading: false);
      return e.toString();
    }
  }

  /// Tells the server about the session (background). No internet / slow server = the session simply runs on the phone.
  Future<String> _registerSession() async {
    try {
      final bl = await ref.read(blocklistProvider.future);
      final apps = (bl['apps'] as List).map((a) => a['packageName'] as String).toList();
      final sid = await ref.read(repoProvider).startFocus(mode: state.mode.name, duration: state.minutes, durationSeconds: state.durationSec, strictLock: state.strict, blockedApps: apps);
      if (state.running) {
        state = state.copy(sessionId: sid);
        await _persist();
      }
      return sid;
    } on ApiException catch (e) {
      // Only a real refusal (login expired / suspended) stops the session. Network trouble does not.
      if (e.status == 401 || e.status == 403) {
        await _cancelLocal();
        ref.read(timerNoticeProvider.notifier).state = e.code == 'PRO_REQUIRED' ? kProRequired : e.message;
      }
      return '';
    } catch (_) {
      return '';
    }
  }

  /// Stops the session on the phone only (server refused it).
  Future<void> _cancelLocal() async {
    _sidFuture = null;
    _t?.cancel();
    MusicService.stop();
    await Blocker.stopBlocking(force: true);
    state = TimerState(mode: state.mode, durationSec: state.durationSec, music: state.music);
    await ref.read(prefsProvider).remove('timer');
  }

  /// The session id, waiting a little for the background call when it has not arrived yet.
  Future<String?> _sessionId() async {
    final id = state.sessionId;
    if (id != null && id.isNotEmpty) return id;
    final f = _sidFuture;
    if (f == null) return null;
    final v = await f.timeout(const Duration(seconds: 8), onTimeout: () => '');
    return v.isEmpty ? null : v;
  }

  /// Strict mode can only be switched on while a timer is running. It switches off by itself when the timer ends.
  /// It turns ON at once on the phone; the server confirms in the background. If the server refuses (not PRO), it switches back off.
  Future<String?> enableStrict() async {
    if (!state.running || state.paused) return 'Start the timer first, then turn on Strict mode.';
    if (state.mode == FocusMode.stopwatch) return 'Strict mode needs a countdown timer.';
    if (state.strict) return null;
    state = state.copy(strict: true);
    await Blocker.setStrictLock(true);
    await _persist();
    _confirmStrict();
    return null;
  }

  Future<void> _confirmStrict() async {
    try {
      final sid = await _sessionId();
      if (sid != null) await ref.read(repoProvider).strictOn(sid);
    } on ApiException catch (e) {
      if (e.status != null && e.status! < 500) {
        state = state.copy(strict: false);
        await Blocker.setStrictLock(false);
        await _persist();
        ref.read(timerNoticeProvider.notifier).state = e.code == 'PRO_REQUIRED' ? kProRequired : e.message;
      }
    } catch (_) {}
  }

  Future<void> pause() async {
    if (!state.running || state.paused || state.strict) return;
    _t?.cancel();
    if (state.mode == FocusMode.stopwatch) {
      _pausedElapsed = state.seconds;
    } else {
      _pausedRemaining = state.seconds;
    }
    state = state.copy(paused: true);
    await Blocker.stopBlocking(force: true);
    MusicService.stop();
    await _persist();
  }

  Future<void> resume() async {
    if (!state.paused) return;
    final now = DateTime.now();
    if (state.mode == FocusMode.stopwatch) {
      _anchor = now.subtract(Duration(seconds: _pausedElapsed));
    } else {
      _endAt = now.add(Duration(seconds: _pausedRemaining));
    }
    state = state.copy(paused: false);
    await Blocker.startBlocking(endTimeMs: _endAt?.millisecondsSinceEpoch ?? 0, strict: state.strict);
    _startTicker();
    MusicService.play(state.music);
    await _persist();
  }

  /// Normal end by user (not allowed when Strict Lock is ON).
  Future<String?> end() async {
    if (!state.running) return null;
    if (state.strict && state.mode != FocusMode.stopwatch && _endAt != null && _endAt!.isAfter(DateTime.now())) {
      return 'Strict Lock is ON. Use Emergency Unlock.';
    }
    return _finish(emergency: false, breakAfter: false);
  }

  Future<String?> emergencyUnlock() async => _finish(emergency: true, breakAfter: false);

  Future<void> _complete() async {
    if (_completing) return;
    _completing = true;
    await _finish(emergency: false, breakAfter: state.mode == FocusMode.pomodoro, completed: true);
    _completing = false;
  }

  /// Milestone card: only ONCE a day, and only when the user has studied more than 1 hour today. Real numbers only.
  Future<void> _milestone(int sessionSecs) async {
    try {
      final prefs = ref.read(prefsProvider);
      final now = DateTime.now();
      final day = '${now.year}-${now.month}-${now.day}';
      if (prefs.getString('milestone_day') == day) return;
      final repo = ref.read(repoProvider);
      final st = await repo.stats();
      final todaySec = (st['today'] as num).toInt();
      if (todaySec < 3600) return;
      // what was blocked: upload the phone's queue first, then read today's summary
      var blocked = 0;
      final apps = <String>[];
      try {
        final ev = await Blocker.peekBlockedLog();
        if (ev.isNotEmpty) {
          await repo.logBlocked(ev);
          await Blocker.acknowledgeBlockedLog(ev.map((e) => e['id']?.toString()).whereType<String>().toList());
        }
        final log = await repo.blockedLog(days: 1);
        for (final r in (log['summary'] as List? ?? const [])) {
          blocked += (r['count'] as num).toInt();
          if (apps.length < 3) apps.add('${r['appName']}');
        }
      } catch (_) {}
      await prefs.setString('milestone_day', day);
      ref.read(completedProvider.notifier).state = {
        'minutes': todaySec ~/ 60, 'todaySeconds': todaySec, 'sessionSeconds': sessionSecs,
        'streak': (st['streak'] as num?)?.toInt() ?? 0, 'blocked': blocked, 'blockedApps': apps,
      };
    } catch (_) {}
  }

  Future<String?> _finish({required bool emergency, required bool breakAfter, bool completed = false}) async {
    _t?.cancel();
    final sid = await _sessionId();
    _sidFuture = null;
    final wasStrict = state.strict;
    final secs = completed ? _total : _focusSeconds;
    final mode = state.mode, durationSec = state.durationSec, music = state.music;
    MusicService.stop();
    await Blocker.stopBlocking(force: true);
    String? err;
    if (sid != null) {
      try {
        if (wasStrict) {
          try {
            await ref.read(repoProvider).strictOff(sessionId: sid, emergency: emergency);
          } catch (_) {}
        }
        await ref.read(repoProvider).endFocus(sid, secs, emergency: emergency);
      } on ApiException catch (e) {
        err = e.message;
      }
    }
    ref.invalidate(statsProvider);
    ref.invalidate(historyProvider);
    if (completed) _milestone(secs);
    if (completed) NotificationService.show('Focus complete 🎉', 'Great work! You focused for ${secs ~/ 60} min.');
    if (breakAfter) {
      _endAt = DateTime.now().add(const Duration(minutes: 5));
      state = TimerState(mode: mode, durationSec: durationSec, music: music, onBreak: true, breakSeconds: 300);
      await ref.read(prefsProvider).remove('timer');
      _startTicker();
    } else {
      state = TimerState(mode: mode, durationSec: durationSec, music: music);
      await ref.read(prefsProvider).remove('timer');
    }
    return err;
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }
}
