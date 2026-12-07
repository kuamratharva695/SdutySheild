import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../core/providers.dart';
import '../core/theme/app_theme.dart';
import '../core/ui.dart';
import '../core/widgets.dart';
import '../services/blocker_service.dart';

class _Step {
  final List<List<Object>> bubble;
  final String row, perm, next, why, foot;
  const _Step(this.bubble, this.row, this.perm, this.next, this.why, this.foot);
}

const _steps = <String, _Step>{
  'usage': _Step([['To ', false], ['find your distracting apps', true], [', we need usage access.', false]], 'Usage permission', 'usage', '/perm/accessibility', 'Usage access lets Study Lock see which app is open, so it can block distracting apps and apply daily limits.', 'google'),
  'accessibility': _Step([['To ', false], ['block distracting apps', true], [', we need accessibility access.', false]], 'Accessibility permission', 'accessibility', '/perm/overlay', 'Accessibility lets Study Lock detect a blocked app, Reels/Shorts and protect Settings during Strict Lock. It never reads your messages or passwords.', 'privacy'),
  'overlay': _Step([['Blocking distracting apps', true], [' requires permission to display over other apps.', false]], 'Display over other apps', 'overlay', '/perm/background', 'This permission shows the Blocked screen on top of a distracting app.', 'dpiit'),
  'background': _Step([['To keep the ', false], ['focus timer', true], [' running, we need background access.', false]], 'Background permission', 'battery', '/gift', 'Background access stops Android from killing your focus timer.', 'privacy'),
};

class PermStepScreen extends StatefulWidget {
  final String step;
  const PermStepScreen({super.key, required this.step});
  @override
  State<PermStepScreen> createState() => _Ps();
}

class _Ps extends State<PermStepScreen> with WidgetsBindingObserver {
  _Step get s => _steps[widget.step]!;
  bool _ok = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _check();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState st) {
    if (st == AppLifecycleState.resumed) _check();
  }

  Future<void> _check() async {
    final ok = await Blocker.checkPermission(s.perm);
    if (!mounted) return;
    setState(() => _ok = ok);
    if (ok) context.go(s.next);
  }

  Future<void> _allow() async {
    if (widget.step == 'overlay') {
      await context.push('/perm/guide');
    } else {
      await Blocker.openPermission(s.perm);
    }
  }

  @override
  Widget build(BuildContext context) {
    final idx = _steps.keys.toList().indexOf(widget.step);
    return Scaffold(
      body: AppBg(plain: true, child: Padding(padding: const EdgeInsets.fromLTRB(22, 16, 22, 28), child: Column(children: [
        Row(children: [
          Expanded(child: ClipRRect(borderRadius: BorderRadius.circular(4), child: LinearProgressIndicator(value: (idx + 1) / _steps.length * .9, minHeight: 8, backgroundColor: const Color(0xFF2A2B2C), color: const Color(0xFF5BD65A)))),
          TextButton(onPressed: () => context.go(s.next), child: const Text('Skip', style: TextStyle(color: C.muted))),
        ]),
        const Spacer(flex: 3),
        Row(children: [const MascotAvatar(size: 76), const SizedBox(width: 10), Expanded(child: Bubble(s.bubble, fs: 17))]),
        const SizedBox(height: 28),
        Container(padding: const EdgeInsets.fromLTRB(20, 10, 12, 10), decoration: BoxDecoration(color: const Color(0xFF141516), borderRadius: BorderRadius.circular(20)), child: Row(children: [
          Expanded(child: Text(s.row, style: const TextStyle(fontSize: 16))),
          FilledButton(onPressed: _ok ? null : _allow, style: FilledButton.styleFrom(minimumSize: const Size(84, 44), backgroundColor: const Color(0xFFF6FFF0), foregroundColor: C.ink), child: Text(_ok ? 'Allowed' : 'Allow', style: const TextStyle(fontWeight: FontWeight.w700))),
        ])),
        const SizedBox(height: 40),
        if (s.foot == 'dpiit') const DpiitFooter(),
        if (s.foot == 'privacy') const Row(mainAxisAlignment: MainAxisAlignment.center, children: [Text('Your privacy matters to us ', style: TextStyle(color: C.muted)), Icon(Icons.favorite, size: 16, color: C.ok)]),
        if (s.foot == 'google') const Text('Accelerated by Google', style: TextStyle(color: C.muted)),
        const Spacer(flex: 4),
        InkWell(borderRadius: BorderRadius.circular(27), onTap: () => showDialog(context: context, builder: (d) => AlertDialog(title: const Text('Why this permission?'), content: Text(s.why), actions: [TextButton(onPressed: () => Navigator.pop(d), child: const Text('OK'))])), child: Container(height: 54, padding: const EdgeInsets.symmetric(horizontal: 18), decoration: BoxDecoration(color: const Color(0xFF18191A), borderRadius: BorderRadius.circular(27)), child: const Row(children: [CircleAvatar(radius: 13, backgroundColor: Color(0xFF333333), child: Text('?', style: TextStyle(color: Colors.grey))), SizedBox(width: 12), Expanded(child: Text('Why these permissions?', style: TextStyle(color: Color(0xFF8A8D8A), fontSize: 16))), Icon(Icons.chevron_right, color: Colors.grey)]))),
      ]))),
    );
  }
}

// 12 Popup guide (Display pop-ups while in background)
class PopupGuideScreen extends StatelessWidget {
  const PopupGuideScreen({super.key});
  @override
  Widget build(BuildContext context) {
    const steps = ['Scroll down and tap on "Apps"', 'Tap on "Special Apps"', 'Tap on "Display pop up while in background"', 'Scroll down and tap on "Study Lock"', 'Turn on the "Display pop-ups" toggle'];
    return Scaffold(
      backgroundColor: const Color(0xFF0B0B0C),
      body: SafeArea(child: Column(children: [
        Container(color: const Color(0xFF050505), padding: const EdgeInsets.fromLTRB(8, 8, 20, 18), child: Column(children: [
          Row(children: [IconButton(onPressed: () => context.pop(), icon: const Icon(Icons.arrow_back)), const Expanded(child: Text('Display pop-ups while in background', style: TextStyle(fontSize: 17)))]),
          Container(width: 110, height: 110, margin: const EdgeInsets.only(top: 8), padding: const EdgeInsets.all(14), decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xFF0D2412), border: Border.all(color: const Color(0xFF234D22), width: 3)), child: const Mascot()),
          const SizedBox(height: 8),
          const Text('Study Lock', style: TextStyle(fontSize: 21, fontWeight: FontWeight.w600)),
          const Text('53.2.1550', style: TextStyle(fontSize: 13, color: C.muted)),
          const SizedBox(height: 12),
          Container(height: 48, padding: const EdgeInsets.symmetric(horizontal: 16), decoration: BoxDecoration(color: const Color(0xFF1A1A1A), borderRadius: BorderRadius.circular(14)), child: Row(children: [const Expanded(child: Text('Display pop-ups while in background')), Switch(value: false, onChanged: null)])),
          const Padding(padding: EdgeInsets.fromLTRB(8, 8, 8, 10), child: Text('This permission allows background apps to appear on the screen and interrupt or replace currently active apps.', style: TextStyle(color: C.muted, fontSize: 12.5))),
          const Chip(label: Text('Step 5', style: TextStyle(color: C.ink, fontWeight: FontWeight.w700)), backgroundColor: Color(0xFFF6FFF0)),
        ])),
        Expanded(child: ListView(padding: const EdgeInsets.fromLTRB(26, 20, 26, 8), children: [
          for (var i = 0; i < steps.length; i++) Padding(padding: const EdgeInsets.only(bottom: 14), child: Row(children: [CircleAvatar(radius: 12, backgroundColor: C.ok, child: Text('${i + 1}', style: const TextStyle(color: C.ink, fontSize: 13, fontWeight: FontWeight.w800))), const SizedBox(width: 12), Expanded(child: Text(steps[i], style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600, height: 1.3)))])),
        ])),
        Padding(padding: const EdgeInsets.fromLTRB(22, 0, 22, 22), child: BigButton('Got it!', () async {
          await Blocker.openPermission('overlay');
          if (context.mounted) context.pop();
        }, kind: 1)),
      ])),
    );
  }
}

// Gift box: only the wobbling transparent gift, tap anywhere to claim (saved on backend)
class GiftScreen extends ConsumerStatefulWidget {
  const GiftScreen({super.key});
  @override
  ConsumerState<GiftScreen> createState() => _Gf();
}

class _Gf extends ConsumerState<GiftScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200))..repeat(reverse: true);
  bool _busy = false;
  @override
  void initState() {
    super.initState();
    ref.read(repoProvider).giftStatus().then((g) {
      if (g['claimed'] == true && mounted) context.go('/pro');
    }).catchError((_) {});
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Future<void> _claim() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await ref.read(repoProvider).claimGift();
      if (mounted) context.go('/pro');
    } catch (e) {
      if (mounted) toast(context, e.toString());
      setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: AppBg(child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: _claim, child: Center(child: AnimatedBuilder(
          animation: _c,
          builder: (_, child) => Transform.rotate(angle: (_c.value - .5) * .17, child: Transform.scale(scale: 1 + _c.value * .05, child: child)),
          child: Image.asset('assets/images/gift_box.png', fit: BoxFit.contain, semanticLabel: 'Gift box, tap to open'),
        )))),
      );
}
