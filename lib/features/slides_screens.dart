import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../core/providers.dart';
import '../core/theme/app_theme.dart';
import '../core/ui.dart';
import '../core/widgets.dart';
import '../services/blocker_service.dart';

double _iv(double t, double a, double b) => ((t - a) / (b - a)).clamp(0.0, 1.0);

Widget _phone(Widget child) => Container(
      width: 262, height: 430,
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(40), border: Border.all(color: const Color(0xFF2B2D2B), width: 5), gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF123316), Color(0xFF0B0C0B)])),
      child: ClipRRect(borderRadius: BorderRadius.circular(34), child: child),
    );

/// Three animated intro slides: Shorts/Reels, Notifications, Home-screen widget.
class SlideScreen extends ConsumerStatefulWidget {
  final int index;
  const SlideScreen({super.key, required this.index});
  @override
  ConsumerState<SlideScreen> createState() => _Sl();
}

class _Sl extends ConsumerState<SlideScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: Duration(seconds: widget.index == 1 ? 9 : 5))..repeat();
  Timer? _t;
  int _flip = 0;

  @override
  void initState() {
    super.initState();
    if (widget.index == 0) _t = Timer.periodic(const Duration(milliseconds: 2600), (_) => setState(() => _flip = 1 - _flip));
  }

  @override
  void dispose() {
    _c.dispose();
    _t?.cancel();
    super.dispose();
  }

  void _next() => context.go(widget.index >= 2 ? '/perm/restricted' : '/slides/${widget.index + 1}');

  Widget _reels() {
    final reels = _flip == 0;
    return _phone(Stack(children: [
      Positioned.fill(child: Container(decoration: const BoxDecoration(gradient: RadialGradient(center: Alignment(0, -.1), radius: .8, colors: [Color(0xFF1B3D1E), Colors.transparent])))),
      Center(child: AnimatedSwitcher(duration: const Duration(milliseconds: 450), child: Column(key: ValueKey(_flip), mainAxisSize: MainAxisSize.min, children: [
        Container(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4), decoration: BoxDecoration(color: const Color(0xFFB6FF8F), borderRadius: BorderRadius.circular(12)), child: Text(reels ? 'REELS' : 'SHORTS', style: const TextStyle(color: C.ink, fontWeight: FontWeight.w800, fontSize: 11))),
        const SizedBox(height: 26),
        Stack(clipBehavior: Clip.none, children: [BrandIcon(reels ? 'com.instagram.android' : 'com.google.android.youtube', size: 74), Positioned(right: -6, bottom: -6, child: Container(padding: const EdgeInsets.all(5), decoration: const BoxDecoration(color: Color(0xFF2B2D2B), shape: BoxShape.circle), child: const Icon(Icons.lock, size: 14, color: C.gold)))]),
        const SizedBox(height: 16),
        Text(reels ? 'Instagram Reels\nare blocked!' : 'YouTube Shorts\nare blocked!', textAlign: TextAlign.center, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, height: 1.25)),
      ]))),
    ]));
  }

  Widget _notifs() => AnimatedBuilder(animation: _c, builder: (_, __) {
        final t = _c.value;
        const items = [('com.whatsapp', 'WhatsApp', '24 new messages. You are missing out!'), ('com.instagram.android', 'Instagram', 'Someone liked your story'), ('com.google.android.youtube', 'YouTube', 'A new video just dropped. Watch now.'), ('com.snapchat.android', 'Snapchat', 'Sofia sent you a snap')];
        final listOp = (1 - _iv(t, .36, .5));
        final pillOp = _iv(t, .32, .4) * (1 - _iv(t, .58, .64));
        final endOp = _iv(t, .62, .74);
        return _phone(Stack(children: [
          Opacity(opacity: listOp, child: Padding(padding: const EdgeInsets.fromLTRB(14, 28, 14, 0), child: Column(children: [
            const Text('9:41', style: TextStyle(fontSize: 46, fontWeight: FontWeight.w300)),
            const SizedBox(height: 14),
            for (var i = 0; i < items.length; i++) Opacity(opacity: _iv(t, .02 + i * .06, .1 + i * .06), child: Transform.translate(offset: Offset(0, 16 * (1 - _iv(t, .02 + i * .06, .1 + i * .06))), child: Container(margin: const EdgeInsets.only(bottom: 8), padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: const Color(0xFF242624), borderRadius: BorderRadius.circular(14)), child: Row(children: [BrandIcon(items[i].$1, size: 26, bundled: true), const SizedBox(width: 10), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(items[i].$2, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)), Text(items[i].$3, style: const TextStyle(fontSize: 10, color: C.muted))]))])))),
          ]))),
          Opacity(opacity: pillOp, child: Center(child: Container(width: 190, height: 48, padding: const EdgeInsets.all(5), decoration: BoxDecoration(color: Color.lerp(const Color(0xFF2B2D2B), const Color(0xFFB6FF8F), _iv(t, .4, .52)), borderRadius: BorderRadius.circular(24)), child: Stack(children: [
            Center(child: Text(_iv(t, .5, .54) > .5 ? 'Notifications blocked' : 'Block notifications', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: _iv(t, .5, .54) > .5 ? C.ink : Colors.white))),
            Align(alignment: Alignment(-1 + 2 * _iv(t, .4, .52), 0), child: Container(width: 38, height: 38, decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle), child: const Icon(Icons.notifications_off, size: 20, color: C.ink))),
          ])))),
          Opacity(opacity: endOp, child: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.notifications_off, size: 64, color: C.green.withOpacity(.85)), const SizedBox(height: 14),
            const Text('Notifications are blocked.', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)), const SizedBox(height: 4),
            const Text('You can focus better now.', style: TextStyle(fontSize: 12, color: C.muted)),
          ]))),
        ]));
      });

  Widget _widget() {
    final goal = (int.tryParse(('${ref.watch(onboardingProvider).valueOrNull?['studyGoal'] ?? '5 hr'}').split(' ').first) ?? 5).clamp(1, 12);
    final done = (goal / 2).ceil();
    return _phone(Padding(padding: const EdgeInsets.all(20), child: Align(alignment: Alignment.topLeft, child: Container(width: 150, height: 150, decoration: BoxDecoration(borderRadius: BorderRadius.circular(22), gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF1F5A28), Color(0xFF0F2A14)])), child: Stack(children: [
      Positioned(left: 12, top: 12, child: SizedBox(width: 66, height: 66, child: Stack(alignment: Alignment.center, children: [CircularProgressIndicator(value: done / goal, strokeWidth: 7, color: C.green, backgroundColor: Colors.white24), Column(mainAxisSize: MainAxisSize.min, children: [Text('${done}h', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17)), Text('of ${goal}h', style: const TextStyle(fontSize: 9, color: C.muted))])]))),
      Positioned(right: 4, bottom: 0, child: Mascot(size: 76)),
      const Positioned(left: 12, bottom: 12, child: Text('Halfway!', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13))),
    ])))));
  }

  @override
  Widget build(BuildContext context) {
    final i = widget.index;
    final titles = [
      ['Scrolling while studying?', 'Study Shield blocks Shorts & Reels'],
      ['Notifications distract you.', 'Study Shield blocks them while you study'],
      ['Keep track of your goal on', 'your home screen'],
    ];
    return Scaffold(
      body: AppBg(plain: true, child: Padding(padding: const EdgeInsets.fromLTRB(22, 18, 22, 24), child: Column(children: [
        Text(titles[i][0], textAlign: TextAlign.center, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800)),
        Text(titles[i][1], textAlign: TextAlign.center, style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800, color: i == 2 ? Colors.white : const Color(0xFF9BE870))),
        Expanded(child: Center(child: FittedBox(child: i == 0 ? _reels() : i == 1 ? _notifs() : _widget()))),
        if (i == 2) ...[
          BigButton('Add widget', () async {
            final goalH = (int.tryParse(('${ref.read(onboardingProvider).valueOrNull?['studyGoal'] ?? '2 hr'}').split(' ').first) ?? 2).clamp(1, 12);
            await Blocker.updateWidget(0, goalH * 3600);
            final ok = await Blocker.addWidget();
            if (!ok && context.mounted) toast(context, 'Long-press your home screen, tap Widgets and pick Study Shield');
            _next();
          }, kind: 1),
          TextButton(onPressed: _next, child: const Text('Skip', style: TextStyle(color: C.muted, fontSize: 17))),
        ] else
          BigButton('Continue', _next, kind: 1),
      ]))),
    );
  }
}
