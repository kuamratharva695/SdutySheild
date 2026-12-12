import 'dart:math';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../core/providers.dart';
import '../core/theme/app_theme.dart';
import '../core/ui.dart';
import '../core/widgets.dart';
import '../services/blocker_service.dart';
import '../services/timer_service.dart';
import 'emergency.dart';

class _Ring extends CustomPainter {
  final double v;
  _Ring(this.v);
  @override
  void paint(Canvas c, Size s) {
    final r = Rect.fromLTWH(10, 10, s.width - 20, s.height - 20);
    c.drawArc(r, 0, 2 * pi, false, Paint()..style = PaintingStyle.stroke..strokeWidth = 8..color = const Color(0xFF1C241D));
    c.drawArc(r, -pi / 2, 2 * pi * v.clamp(0.0, 1.0), false, Paint()..style = PaintingStyle.stroke..strokeWidth = 8..strokeCap = StrokeCap.round..color = const Color(0xFF7ED957));
  }

  @override
  bool shouldRepaint(_Ring o) => o.v != v;
}

String _ms(int s) => '${(s ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';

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
    ref.read(onboardingProvider.future).then((o) {
      final m = o['studyTime'];
      if (m is num && !ref.read(timerProvider).running) ref.read(timerProvider.notifier).setMinutes(m.toInt());
    }).catchError((_) {});
  }

  @override
  void dispose() {
    _permissionPoll?.cancel();
    super.dispose();
  }

  Future<void> _checkPermissions() async {
    var missing = 0;
    for (final type in const ['accessibility', 'overlay', 'usage', 'battery']) {
      if (!await Blocker.checkPermission(type)) missing++;
    }
    if (mounted && missing != _missingPermissions) setState(() => _missingPermissions = missing);
  }

  Future<void> _start() async {
    final s = ref.read(settingsProvider).valueOrNull;
    final n = ref.read(timerProvider.notifier);
    n.setStrict(s?['strictLock'] == true);
    final err = await n.start();
    if (!mounted || err == null) return;
    if (err == 'NEED_ACCESSIBILITY') {
      toast(context, 'Allow Accessibility to block apps');
      context.push('/perm/accessibility');
    } else if (err == 'NEED_ADMIN') {
      toast(context, 'Strict Lock needs Device Admin so the app cannot be uninstalled. Tap Activate.');
      await Blocker.openPermission('deviceAdmin');
    } else {
      toast(context, err);
    }
  }

  Future<void> _pickMinutes() async {
    final t = ref.read(timerProvider);
    if (t.running) return;
    final c = TextEditingController(text: '${t.minutes}');
    final v = await showDialog<int>(context: context, builder: (d) => AlertDialog(title: const Text('Study time (minutes)'), content: Column(mainAxisSize: MainAxisSize.min, children: [
      Wrap(spacing: 8, children: [for (final m in [15, 30, 45, 60, 90, 120]) ActionChip(label: Text('${m}m'), onPressed: () => Navigator.pop(d, m))]),
      TextField(controller: c, keyboardType: TextInputType.number),
    ]), actions: [TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancel')), TextButton(onPressed: () => Navigator.pop(d, int.tryParse(c.text)), child: const Text('Set'))]));
    if (v != null && v >= 5 && v <= 360) ref.read(timerProvider.notifier).setMinutes(v);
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
    final settings = ref.watch(settingsProvider).valueOrNull;
    final ach = ref.watch(achievementsProvider).valueOrNull;
    final goalH = int.tryParse(('${ref.watch(onboardingProvider).valueOrNull?['studyGoal'] ?? ''}').split(' ').first) ?? 0;
    final blocks = max(1, goalH * 60 ~/ max(1, t.minutes));
    final blockNo = min(blocks, ((ach?['todayBlocks'] ?? 0) as num).toInt() + 1);
    final score = ach?['focusScore'];
    final stt = ref.watch(statsProvider).valueOrNull;
    if (stt != null) Blocker.updateWidget((stt['today'] as num).toInt(), (goalH > 0 ? goalH : 2) * 3600);
    final total = t.minutes * 60;
    final big = t.onBreak ? t.breakSeconds : (t.running ? t.seconds : total);
    final strictShown = settings?['strictLock'] == true || t.strict;
    return Scaffold(
      body: Stack(children: [
        AppBg(glow: true, child: Padding(padding: const EdgeInsets.symmetric(horizontal: 26), child: Column(children: [
          Row(children: [
            IconButton(tooltip: 'Menu', onPressed: () => showModalBottomSheet(context: context, backgroundColor: const Color(0xFF111A13), builder: (c) => Column(mainAxisSize: MainAxisSize.min, children: [
              ListTile(leading: const Icon(Icons.apps), title: const Text('Block Apps'), onTap: () { Navigator.pop(c); context.push('/apps'); }),
              ListTile(leading: const Icon(Icons.language), title: const Text('Internet Protection'), onTap: () { Navigator.pop(c); context.push('/websites'); }),
              ListTile(leading: const Icon(Icons.schedule), title: const Text('Study Schedule'), onTap: () { Navigator.pop(c); context.push('/schedule'); }),
            ])), icon: const Icon(Icons.menu, size: 30)),
            const Expanded(child: Center(child: Text('Study Lock', style: TextStyle(color: Color(0xFF7ED957), fontWeight: FontWeight.w700, fontSize: 17)))),
            const SizedBox(width: 48),
          ]),
          if (_missingPermissions > 0)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Material(
                color: const Color(0xFF5A3A12),
                borderRadius: BorderRadius.circular(14),
                child: InkWell(
                  onTap: () => context.push('/permissions'),
                  borderRadius: BorderRadius.circular(14),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(children: [
                      const Icon(Icons.warning_amber_rounded, color: Color(0xFFFFC857)),
                      const SizedBox(width: 10),
                      Expanded(child: Text('Fix Permissions ($_missingPermissions Missing)',
                          style: const TextStyle(fontWeight: FontWeight.w700))),
                      const Icon(Icons.chevron_right),
                    ]),
                  ),
                ),
              ),
            ),
          const SizedBox(height: 14),
          Text(t.running ? 'Study in Progress\nStay Focused!' : (t.onBreak ? 'Break time\nRelax a little' : 'Ready to Study\nStay Focused!'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 27, fontWeight: FontWeight.w700, height: 1.3)),
          const SizedBox(height: 18),
          SizedBox(width: 280, height: 310, child: Stack(alignment: Alignment.topCenter, children: [
            GestureDetector(onTap: _pickMinutes, child: SizedBox(width: 280, height: 280, child: CustomPaint(painter: _Ring(t.running ? t.seconds / total : 1), child: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(_ms(big), style: const TextStyle(fontSize: 56, fontWeight: FontWeight.w700)),
              Text(t.running ? 'Time Remaining' : (t.onBreak ? 'Break' : 'Tap to change time'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w500)),
            ]))))),
            Positioned(bottom: 0, child: Material(color: C.green, shape: const CircleBorder(), child: InkWell(customBorder: const CircleBorder(), onTap: t.loading ? null : () {
              if (!t.running) {
                _start();
                return;
              }
              if (t.strict) {
                toast(context, 'Strict Lock is ON. Pause is locked.');
                return;
              }
              t.paused ? n.resume() : n.pause();
            }, child: SizedBox(width: 74, height: 74, child: Icon(t.running && !t.paused ? Icons.pause : Icons.play_arrow, size: 40, color: C.ink, semanticLabel: t.running ? 'Pause' : 'Start'))))),
          ])),
          Stack(clipBehavior: Clip.none, alignment: Alignment.topCenter, children: [
            Row(children: [
              Expanded(child: _Card(icon: Icons.grid_view_rounded, color: const Color(0xFF1F8FB0), title: 'Study\nBlock', value: '$blockNo of $blocks')),
              const SizedBox(width: 12),
              Expanded(child: _Card(icon: Icons.auto_awesome, color: const Color(0xFF2C4A1A), title: 'Focus\nScore', value: score == null ? '—' : '$score%')),
            ]),
            if (strictShown) const Positioned(top: -31, child: GoldLock()),
          ]),
          const Spacer(),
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
