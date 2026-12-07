import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'theme/app_theme.dart';

class Mascot extends StatelessWidget {
  final double size;
  const Mascot({super.key, this.size = 120});
  @override
  Widget build(BuildContext context) => Image.asset('assets/images/logo.png', width: size, height: size, fit: BoxFit.contain, semanticLabel: 'Study Lock mascot');
}

class MascotAvatar extends StatelessWidget {
  final double size;
  const MascotAvatar({super.key, this.size = 72});
  @override
  Widget build(BuildContext context) => Container(
        width: size, height: size, padding: EdgeInsets.all(size * .14),
        decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xFF0F2412), border: Border.all(color: const Color(0xFF3F7A35), width: 2)),
        child: Mascot(size: size * .7),
      );
}

/// Dark green-black background. plain = flat black (quiz "fixed" screens). glow = rounded green frame.
class AppBg extends StatelessWidget {
  final Widget child;
  final bool plain, glow;
  const AppBg({super.key, required this.child, this.plain = false, this.glow = false});
  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity, height: double.infinity,
        decoration: BoxDecoration(
          color: plain ? const Color(0xFF0B0B0C) : null,
          gradient: plain ? null : const RadialGradient(center: Alignment(0, -.3), radius: 1.3, colors: [Color(0xFF0B3D12), Color(0xFF031A08), Color(0xFF010A04)], stops: [0, .45, 1]),
        ),
        child: Stack(children: [
          if (glow) Positioned.fill(child: Padding(padding: const EdgeInsets.all(8), child: DecoratedBox(decoration: BoxDecoration(borderRadius: BorderRadius.circular(38), border: Border.all(color: C.green.withOpacity(.55), width: 1.5), boxShadow: [BoxShadow(color: C.green.withOpacity(.3), blurRadius: 18)])))),
          SafeArea(child: child),
        ]),
      );
}

class BigButton extends StatelessWidget {
  final String text;
  final VoidCallback? onTap;
  final int kind; // 0 green, 1 white, 2 dark, 3 grey (disabled look)
  const BigButton(this.text, this.onTap, {super.key, this.kind = 0});
  @override
  Widget build(BuildContext context) {
    final bg = [C.green, const Color(0xFFF6FFF0), const Color(0xFF1D1E1E), const Color(0xFF3A3A3C)][kind];
    final fg = [C.ink, C.ink, Colors.white, const Color(0xFF9A9A9E)][kind];
    return SizedBox(
      width: double.infinity, height: 56,
      child: FilledButton(onPressed: onTap, style: FilledButton.styleFrom(backgroundColor: bg, foregroundColor: fg, disabledBackgroundColor: bg, disabledForegroundColor: fg, elevation: 0),
          child: Text(text, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700))),
    );
  }
}

class Bubble extends StatelessWidget {
  final List<List<Object>> parts; // [text, highlighted?]
  final double fs;
  const Bubble(this.parts, {super.key, this.fs = 18});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
        decoration: BoxDecoration(color: const Color(0xFF242526), borderRadius: BorderRadius.circular(20)),
        child: Text.rich(TextSpan(style: TextStyle(fontSize: fs, height: 1.3, fontWeight: FontWeight.w500), children: [for (final p in parts) TextSpan(text: p[0] as String, style: p[1] == true ? const TextStyle(color: Color(0xFF7CD957)) : p[1] == 'red' ? const TextStyle(color: Color(0xFFE5384F)) : null)])),
      );
}

class DpiitFooter extends StatelessWidget {
  const DpiitFooter({super.key});
  @override
  Widget build(BuildContext context) => Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        const Text('Recognized by ', style: TextStyle(color: C.muted, fontSize: 13)),
        Container(width: 18, height: 12, decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFF9933), Color(0xFFFF9933), Colors.white, Colors.white, Color(0xFF138808), Color(0xFF138808)], stops: [0, .33, .33, .66, .66, 1]))),
        const Text(' DPIIT', style: TextStyle(color: C.muted, fontSize: 13)),
      ]);
}

/// Floating pill nav: Home / Achievement / Setting
class NavPill extends StatelessWidget {
  final int index;
  const NavPill(this.index, {super.key});
  @override
  Widget build(BuildContext context) {
    const items = [(Icons.home_outlined, 'Home', '/home'), (Icons.emoji_events_outlined, 'Achievement', '/achievements'), (Icons.settings_outlined, 'Setting', '/settings')];
    return Container(
      width: 244, height: 62,
      decoration: BoxDecoration(color: const Color(0xCC121E14), borderRadius: BorderRadius.circular(31), border: Border.all(color: C.green.withOpacity(.5)), boxShadow: [BoxShadow(color: C.green.withOpacity(.25), blurRadius: 18)]),
      child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
        for (var i = 0; i < 3; i++)
          InkWell(
            borderRadius: BorderRadius.circular(24),
            onTap: () => i == index ? null : context.go(items[i].$3),
            child: Padding(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6), child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(items[i].$1, size: 21, color: i == index ? C.green : const Color(0xFFD8E6D8)),
              Text(items[i].$2, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: i == index ? C.green : const Color(0xFFD8E6D8))),
              if (i == index) Container(margin: const EdgeInsets.only(top: 2), width: 4, height: 4, decoration: const BoxDecoration(color: C.green, shape: BoxShape.circle)),
            ])),
          ),
      ]),
    );
  }
}

class GoldLock extends StatelessWidget {
  final double size;
  const GoldLock({super.key, this.size = 62});
  @override
  Widget build(BuildContext context) => Container(
        width: size, height: size,
        decoration: BoxDecoration(shape: BoxShape.circle, gradient: const RadialGradient(center: Alignment(-.3, -.4), colors: [Color(0xFFFFE866), C.gold, Color(0xFFB8940A)]), boxShadow: [BoxShadow(color: C.gold.withOpacity(.7), blurRadius: 18)]),
        child: Icon(Icons.lock, size: size * .5, color: const Color(0xFF3A2C00), semanticLabel: 'Strict Lock'),
      );
}
