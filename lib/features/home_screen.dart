import 'dart:math';
import 'dart:ui' show FontFeature;
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../core/duration_picker.dart';
import '../core/flip_clock.dart';
import '../core/providers.dart';
import '../core/theme/app_theme.dart';
import '../core/ui.dart';
import '../core/widgets.dart';
import '../services/blocker_service.dart';
import '../services/timer_service.dart';
import 'emergency.dart';
import 'full_clock.dart';

/// HH:MM:SS when 1 hour or more, otherwise MM:SS.
String _clock(int s) {
  s = max(0, s);
  final h = s ~/ 3600, m = (s % 3600) ~/ 60, x = s % 60;
  String two(int v) => v.toString().padLeft(2, '0');
  return h > 0 ? '${two(h)}:${two(m)}:${two(x)}' : '${two(m)}:${two(x)}';
}

// 16 Home timer / 18 with golden Strict Lock
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});
  @override
  ConsumerState<HomeScreen> createState() => _Hm();
}

class _Hm extends ConsumerState<HomeScreen> {
  Timer? _permissionPoll;
  int _missingPermissions = 0;

  @override
  void initState() {
    super.initState();
    _checkPermissions();
    _permissionPoll = Timer.periodic(const Duration(seconds: 3), (_) => _checkPermissions());
    final saved = ref.read(prefsProvider).getInt('studySeconds');
    if (saved != null && !ref.read(timerProvider).running) {
      WidgetsBinding.instance.addPostFrameCallback((_) => ref.read(timerProvider.notifier).setDuration(saved));
    } else {
      ref.read(onboardingProvider.future).then((o) {
        final m = o['studyTime'];
        if (m is num && !ref.read(timerProvider).running) ref.read(timerProvider.notifier).setMinutes(m.toInt());
      }).catchError((_) {});
    }
  }

  @override
  void dispose() {
    _permissionPoll?.cancel();
    super.dispose();
  }

  Future<void> _checkPermissions() async {
    var missing = 0;
    for (final type in const ['accessibility', 'overlay', 'usage', 'battery', 'notificationListener']) {
      if (!await Blocker.checkPermission(type)) missing++;
    }
    if (mounted && missing != _missingPermissions) setState(() => _missingPermissions = missing);
  }

  Future<void> _start() async {
    final err = await ref.read(timerProvider.notifier).start();
    if (!mounted || err == null) return;
    if (err == 'NEED_ACCESSIBILITY') {
      toast(context, 'Allow Accessibility to block apps');
      context.push('/perm/accessibility');
    } else {
      toast(context, err);
    }
  }

  Future<void> _pickDuration() async {
    final t = ref.read(timerProvider);
    if (t.running) return;
    final v = await showDurationPicker(context, initialSec: t.durationSec);
    if (v == null || !mounted) return;
    ref.read(timerProvider.notifier).setDuration(v);
    ref.read(prefsProvider).setInt('studySeconds', v);
  }

  Future<void> _strict(bool on) async {
    if (!on) return;
    final err = await ref.read(timerProvider.notifier).enableStrict();
    if (mounted && err != null) toast(context, err);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(completedProvider, (p, n) {
      if (n != null) {
        ref.invalidate(achievementsProvider);
        context.push('/milestone');
      }
    });
    final t = ref.watch(timerProvider);
    final n = ref.read(timerProvider.notifier);
    final style = ref.watch(timerStyleProvider);
    final ach = ref.watch(achievementsProvider).valueOrNull;
    final goalH = int.tryParse(('${ref.watch(onboardingProvider).valueOrNull?['studyGoal'] ?? ''}').split(' ').first) ?? 0;
    final blocks = max(1, goalH * 3600 ~/ max(60, t.durationSec));
    final blockNo = min(blocks, ((ach?['todayBlocks'] ?? 0) as num).toInt() + 1);
    final score = ach?['focusScore'];
    final stt = ref.watch(statsProvider).valueOrNull;
    if (stt != null) Blocker.updateWidget((stt['today'] as num).toInt(), (goalH > 0 ? goalH : 2) * 3600);
    final big = t.onBreak ? t.breakSeconds : (t.running ? t.seconds : t.durationSec);
    final caption = t.running ? 'Time Remaining' : (t.onBreak ? 'Break' : 'Tap to change time');
    final playing = t.running && !t.paused;
    // Phone turned sideways with the flip clock style: show the clock full screen.
    if (style == 'flip' && MediaQuery.orientationOf(context) == Orientation.landscape) return const FullFlipClock();
    return Scaffold(
      body: Stack(children: [
        AppBg(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 22), child: Column(children: [
          Row(children: [
            IconButton(tooltip: 'Menu', onPressed: () => showModalBottomSheet(context: context, backgroundColor: C.sheet, builder: (c) => Column(mainAxisSize: MainAxisSize.min, children: [
              ListTile(leading: const Icon(Icons.apps), title: const Text('Block Apps'), onTap: () { Navigator.pop(c); context.push('/apps'); }),
              ListTile(leading: const Icon(Icons.language), title: const Text('Internet Protection'), onTap: () { Navigator.pop(c); context.push('/websites'); }),
              ListTile(leading: const Icon(Icons.schedule), title: const Text('Study Schedule'), onTap: () { Navigator.pop(c); context.push('/schedule'); }),
            ])), icon: const Icon(Icons.menu, size: 28)),
            const Expanded(child: Center(child: Text('Study Shield', style: TextStyle(color: C.green, fontWeight: FontWeight.w700, fontSize: 17)))),
            IconButton(tooltip: 'Change timer style', onPressed: () => setTimerStyle(ref, style == 'flip' ? 'digital' : 'flip'), icon: Icon(style == 'flip' ? Icons.timer_outlined : Icons.flip, size: 26)),
          ]),
          if (_missingPermissions > 0)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Material(
                color: const Color(0xFF3A2C12),
                borderRadius: BorderRadius.circular(14),
                child: InkWell(
                  onTap: () => context.push('/permissions'),
                  borderRadius: BorderRadius.circular(14),
                  child: Padding(padding: const EdgeInsets.all(12), child: Row(children: [
                    const Icon(Icons.warning_amber_rounded, color: Color(0xFFFFC857)),
                    const SizedBox(width: 10),
                    Expanded(child: Text('Fix Permissions ($_missingPermissions Missing)', style: const TextStyle(fontWeight: FontWeight.w700))),
                    const Icon(Icons.chevron_right),
                  ])),
                ),
              ),
            ),
          const SizedBox(height: 8),
          Text(t.running ? 'Study in Progress\nStay Focused!' : (t.onBreak ? 'Break time\nRelax a little' : 'Ready to Study\nStay Focused!'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w800, height: 1.25)),
          Expanded(child: Center(child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
            GestureDetector(
              behavior: HitTestBehavior.opaque, onTap: _pickDuration,
              child: Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: style == 'flip'
                  ? FlipClock(seconds: big)
                  : FittedBox(fit: BoxFit.scaleDown, child: Text(_clock(big), style: const TextStyle(fontSize: 84, fontWeight: FontWeight.w300, letterSpacing: 2, fontFeatures: [FontFeature.tabularFigures()])))),
            ),
            if (style == 'flip') IconButton(tooltip: 'Full screen', onPressed: () => context.push('/clock'), icon: const Icon(Icons.fullscreen, color: C.muted, size: 28)),
            const SizedBox(height: 4),
            Text(caption, style: const TextStyle(fontSize: 17, color: C.muted, fontWeight: FontWeight.w500)),
            const SizedBox(height: 22),
            Material(color: C.green, shape: const CircleBorder(), child: InkWell(customBorder: const CircleBorder(), onTap: t.loading ? null : () {
              if (!t.running) {
                _start();
                return;
              }
              if (t.strict) {
                toast(context, 'Strict mode is ON. Pause is locked.');
                return;
              }
              t.paused ? n.resume() : n.pause();
            }, child: SizedBox(width: 68, height: 68, child: Icon(playing ? Icons.pause : Icons.play_arrow, size: 38, color: C.ink, semanticLabel: t.running ? 'Pause' : 'Start')))),
            if (t.running) ...[
              const SizedBox(height: 18),
              _StrictCard(on: t.strict, paused: t.paused, onChanged: _strict),
            ],
          ])))),
          Row(children: [
            Expanded(child: _Card(icon: Icons.grid_view_rounded, color: const Color(0xFF1F8FB0), title: 'Study\nBlock', value: '$blockNo of $blocks')),
            const SizedBox(width: 12),
            Expanded(child: _Card(icon: Icons.auto_awesome, color: const Color(0xFF2C4A1A), title: 'Focus\nScore', value: score == null ? '—' : '$score%')),
          ]),
          const SizedBox(height: 14),
          BigButton(t.running ? 'End Study' : 'Start Study', t.loading ? null : () async {
            if (!t.running) return _start();
            if (t.strict) return showDialog(context: context, barrierDismissible: false, builder: (_) => const EmergencyDialog());
            final e = await n.end();
            if (e != null && context.mounted) toast(context, e);
          }),
          const SizedBox(height: 96),
        ]))),
        const NavBar(0),
      ]),
    );
  }
}

/// Shown only while a timer is running. Strict mode can be switched on here and stays on until the timer ends.
class _StrictCard extends StatelessWidget {
  final bool on, paused;
  final ValueChanged<bool> onChanged;
  const _StrictCard({required this.on, required this.paused, required this.onChanged});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
        decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(20), border: Border.all(color: on ? C.gold.withOpacity(.6) : Colors.transparent)),
        child: Row(children: [
          const GoldLock(size: 40), const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Strict mode', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            Text(on ? 'ON until the timer ends. Uninstalling Study Shield is blocked.' : 'Block uninstalling Study Shield until the timer ends', style: const TextStyle(color: C.muted, fontSize: 12.5, height: 1.25)),
          ])),
          Switch(value: on, onChanged: on || paused ? null : onChanged),
        ]),
      );
}

class _Card extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title, value;
  const _Card({required this.icon, required this.color, required this.title, required this.value});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14), height: 108,
        decoration: BoxDecoration(color: const Color(0xFF1C1C1E), borderRadius: BorderRadius.circular(18), border: Border.all(color: Colors.transparent)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [Container(width: 34, height: 34, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(8)), child: Icon(icon, size: 20, color: Colors.white)), const SizedBox(width: 10), Text(title, style: const TextStyle(fontWeight: FontWeight.w700, height: 1.15))]),
          const Spacer(),
          Text(value, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700)),
        ]),
      );
}
