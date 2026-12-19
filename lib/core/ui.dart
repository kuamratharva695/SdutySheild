import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../services/voice_service.dart';
import 'providers.dart';
import 'theme/app_theme.dart';

class Mascot extends StatelessWidget {
  final double size;
  const Mascot({super.key, this.size = 120});
  @override
  Widget build(BuildContext context) => Image.asset('assets/images/splash.png', width: size, height: size, fit: BoxFit.contain, semanticLabel: 'Study Shield mascot');
}

class MascotAvatar extends StatelessWidget {
  final double size;
  const MascotAvatar({super.key, this.size = 72});
  @override
  Widget build(BuildContext context) => Container(
        width: size, height: size, padding: EdgeInsets.all(size * .14),
        decoration: BoxDecoration(shape: BoxShape.circle, color: C.bg, border: Border.all(color: const Color(0xFF3A3A3C), width: 2)),
        child: Mascot(size: size * .7),
      );
}

/// Golden, softly glowing diamond. Shown next to the e-mail of users who have PRO.
class ProDiamond extends StatefulWidget {
  final double size;
  const ProDiamond({super.key, this.size = 20});
  @override
  State<ProDiamond> createState() => _ProDiamondState();
}

class _ProDiamondState extends State<ProDiamond> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'PRO member',
        child: AnimatedBuilder(
          animation: _c,
          builder: (_, __) => Container(
            decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: [BoxShadow(color: C.gold.withValues(alpha: .30 + _c.value * .35), blurRadius: 8 + _c.value * 8)]),
            child: Icon(Icons.diamond, size: widget.size, color: C.gold),
          ),
        ),
      );
}

/// Full-screen background. Near-black with a soft green glow at the top. No phone-frame border.
class AppBg extends StatelessWidget {
  final Widget child;
  final bool plain, glow; // glow kept for compatibility (ignored)
  final bool strong; // stronger green (splash / radar)
  const AppBg({super.key, required this.child, this.plain = false, this.glow = false, this.strong = false});
  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity, height: double.infinity,
        decoration: BoxDecoration(
          color: C.bg,
          gradient: plain ? null : RadialGradient(center: const Alignment(0, -.9), radius: 1.2, colors: [strong ? const Color(0xFF122412) : const Color(0xFF101410), C.bg], stops: const [0, 1]),
        ),
        child: SafeArea(child: child),
      );
}

/// Floating pill nav, kept above the system navigation bar.
class NavBar extends StatelessWidget {
  final int index;
  const NavBar(this.index, {super.key});
  @override
  Widget build(BuildContext context) => Positioned(bottom: 14 + MediaQuery.of(context).padding.bottom, left: 0, right: 0, child: Center(child: NavPill(index)));
}

/// Real app icon from the phone when installed, otherwise a simple branded circle.
class BrandIcon extends ConsumerWidget {
  final String pkg;
  final double size;
  final bool bundled; // true: use your own PNG from assets/images first (quiz, radar, login)
  const BrandIcon(this.pkg, {super.key, this.size = 44, this.bundled = false});
  // package / key -> PNG file name in assets/images (see LOGOS_NEEDED.md)
  static const assetFor = {
    'google': 'brand_google', 'com.android.chrome': 'brand_chrome', 'com.google.android.youtube': 'brand_youtube',
    'com.android.vending': 'brand_playstore', 'com.openai.chatgpt': 'brand_chatgpt', 'com.whatsapp': 'brand_whatsapp',
    'com.instagram.android': 'brand_instagram', 'com.facebook.katana': 'brand_facebook', 'com.reddit.frontpage': 'brand_reddit',
    'com.snapchat.android': 'brand_snapchat', 'com.twitter.android': 'brand_x',
    'in.mohalla.video': 'brand_moj', 'com.moj.video': 'brand_moj',
  };
  // package -> (logo glyph, background, glyph colour)
  static const _fb = {
    'com.instagram.android': (Icons.camera_alt, Color(0xFFE1306C), Colors.white),
    'com.google.android.youtube': (Icons.play_arrow, Colors.white, Color(0xFFFF0000)),
    'com.facebook.katana': (Icons.public, Color(0xFF1877F2), Colors.white),
    'com.reddit.frontpage': (Icons.forum, Color(0xFFFF4500), Colors.white),
    'com.snapchat.android': (Icons.tag_faces, Color(0xFFFFFC00), Colors.black),
    'com.twitter.android': (Icons.close, Colors.black, Colors.white),
    'com.whatsapp': (Icons.chat, Color(0xFF25D366), Colors.white),
    'com.android.vending': (Icons.store, Color(0xFF0E2A1A), Color(0xFF34A853)),
    'com.android.chrome': (Icons.public, Colors.white, Color(0xFF4285F4)),
  };
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = assetFor[pkg];
    if (bundled && a != null) {
      return Image.asset('assets/images/$a.png', width: size, height: size, fit: BoxFit.contain, errorBuilder: (_, __, ___) => _fallback(ref));
    }
    return _fallback(ref);
  }

  Widget _fallback(WidgetRef ref) {
    final pkg = this.pkg == 'google' ? 'com.android.chrome' : this.pkg;
    final apps = ref.watch(installedAppsProvider).valueOrNull ?? [];
    final m = apps.where((a) => a.pkg == pkg);
    if (m.isNotEmpty && m.first.icon != null) return ClipRRect(borderRadius: BorderRadius.circular(size * .24), child: Image.memory(m.first.icon!, width: size, height: size, gaplessPlayback: true));
    final asset = assetFor[this.pkg];
    if (asset != null) {
      return Image.asset('assets/images/$asset.png', width: size, height: size, fit: BoxFit.contain, errorBuilder: (_, __, ___) => _glyph(pkg));
    }
    return _glyph(pkg);
  }

  Widget _glyph(String pkg) {
    final f = _fb[pkg];
    if (f == null) {
      return Container(width: size, height: size, alignment: Alignment.center, decoration: BoxDecoration(color: const Color(0xFF2A2C2B), borderRadius: BorderRadius.circular(size * .24)), child: Icon(Icons.apps_rounded, size: size * .56, color: Colors.white70)); // neutral app icon, never a letter
    }
    final insta = pkg == 'com.instagram.android';
    return Container(
      width: size, height: size, alignment: Alignment.center,
      decoration: BoxDecoration(color: insta ? null : f.$2, gradient: insta ? const LinearGradient(begin: Alignment.bottomLeft, end: Alignment.topRight, colors: [Color(0xFFFEDA75), Color(0xFFFA7E1E), Color(0xFFD62976), Color(0xFF962FBF), Color(0xFF4F5BD5)]) : null, borderRadius: BorderRadius.circular(size * .24)),
      child: Icon(f.$1, size: size * .52, color: f.$3),
    );
  }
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

/// Speech bubble: words are typed one by one and read aloud (mute with VoiceToggle).
class Bubble extends StatefulWidget {
  final List<List<Object>> parts; // [text, highlight?]
  final double fs;
  final bool speak, center;
  const Bubble(this.parts, {super.key, this.fs = 18, this.speak = true, this.center = false});
  @override
  State<Bubble> createState() => _BubbleState();
}

class _BubbleState extends State<Bubble> {
  Timer? _t;
  int _n = 0;
  late final List<(String, Object)> _tok = [for (final p in widget.parts) for (final m in RegExp(r'\s*\S+\s*').allMatches(p[0] as String)) (m.group(0)!, p[1])];

  @override
  void initState() {
    super.initState();
    if (widget.speak) Voice.speak(widget.parts.map((p) => p[0] as String).join().replaceAll(RegExp(r'\s+'), ' '), this);
    _t = Timer.periodic(const Duration(milliseconds: 140), (t) {
      if (_n >= _tok.length) return t.cancel();
      setState(() => _n++);
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    if (widget.speak) Voice.stopFor(this);
    super.dispose();
  }

  TextSpan _span(int n) => TextSpan(style: TextStyle(fontSize: widget.fs, height: 1.3, fontWeight: FontWeight.w500), children: [
        for (var i = 0; i < n && i < _tok.length; i++) TextSpan(text: _tok[i].$1, style: _tok[i].$2 == true ? const TextStyle(color: Color(0xFF7ED957)) : _tok[i].$2 == 'red' ? const TextStyle(color: Color(0xFFE5384F)) : null),
      ]);

  @override
  Widget build(BuildContext context) {
    final al = widget.center ? TextAlign.center : TextAlign.start;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
      decoration: BoxDecoration(color: const Color(0xFF242526), borderRadius: BorderRadius.circular(20)),
      child: Stack(children: [Opacity(opacity: 0, child: Text.rich(_span(_tok.length), textAlign: al)), Text.rich(_span(_n), textAlign: al)]),
    );
  }
}

/// Speaker on/off for the spoken guide.
class VoiceToggle extends StatefulWidget {
  const VoiceToggle({super.key});
  @override
  State<VoiceToggle> createState() => _VoiceToggleState();
}

class _VoiceToggleState extends State<VoiceToggle> {
  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: Voice.enabled ? 'Mute voice' : 'Unmute voice',
        onPressed: () async {
          await Voice.setEnabled(!Voice.enabled);
          if (mounted) setState(() {});
        },
        icon: Icon(Voice.enabled ? Icons.volume_up : Icons.volume_off, color: C.muted),
      );
}

/// Real multi-colour Google "G".
class GoogleG extends StatelessWidget {
  final double size;
  const GoogleG({super.key, this.size = 22});
  @override
  Widget build(BuildContext context) => Image.asset('assets/images/brand_google.png', width: size, height: size, fit: BoxFit.contain, errorBuilder: (_, __, ___) => _glyph());

  Widget _glyph() => ShaderMask(
        blendMode: BlendMode.srcIn,
        shaderCallback: (r) => const SweepGradient(colors: [Color(0xFF4285F4), Color(0xFF34A853), Color(0xFFFBBC05), Color(0xFFEA4335), Color(0xFF4285F4)], stops: [0, .25, .5, .75, 1]).createShader(r),
        child: Icon(Icons.public, size: size, color: Colors.white),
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
      decoration: BoxDecoration(color: Colors.black, borderRadius: BorderRadius.circular(31), border: Border.all(color: const Color(0xFF242426))),
      child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
        for (var i = 0; i < 3; i++)
          InkWell(
            borderRadius: BorderRadius.circular(24),
            onTap: () => i == index ? null : context.go(items[i].$3),
            child: Padding(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6), child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(items[i].$1, size: 21, color: i == index ? C.green : Colors.white),
              Text(items[i].$2, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: i == index ? C.green : Colors.white)),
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
        decoration: BoxDecoration(shape: BoxShape.circle, gradient: const RadialGradient(center: Alignment(-.3, -.4), colors: [Color(0xFFFFE866), C.gold, Color(0xFFB8940A)]), boxShadow: [BoxShadow(color: C.gold.withValues(alpha: .7), blurRadius: 18)]),
        child: Icon(Icons.lock, size: size * .5, color: const Color(0xFF3A2C00), semanticLabel: 'Strict Lock'),
      );
}
