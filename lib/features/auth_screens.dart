import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../core/providers.dart';
import '../core/theme/app_theme.dart';
import '../core/ui.dart';
import '../core/widgets.dart';

Future<void> goAfterAuth(BuildContext c, WidgetRef ref) async {
  var done = false;
  try {
    done = (await ref.read(repoProvider).getOnboarding())['completed'] == true;
  } catch (_) {}
  if (c.mounted) c.go(done ? '/home' : '/radar');
}

// 01 Splash - mascot only
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});
  @override
  ConsumerState<SplashScreen> createState() => _Sp();
}

class _Sp extends ConsumerState<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _go();
  }

  Future<void> _go() async {
    await Future.delayed(const Duration(milliseconds: 1500));
    final ok = await ref.read(authProvider.notifier).restore();
    if (!mounted) return;
    ok ? await goAfterAuth(context, ref) : context.go('/intro');
  }

  @override
  Widget build(BuildContext context) => Scaffold(body: AppBg(child: Center(child: Mascot(size: 300))));
}

// 02 Focus on Your Studies
class IntroScreen extends StatelessWidget {
  const IntroScreen({super.key});
  @override
  Widget build(BuildContext context) {
    const rows = [(Icons.apps, 'Block Apps & Websites'), (Icons.schedule, 'Set Study Time'), (Icons.bar_chart, 'Track Your Progress')];
    return Scaffold(
      body: AppBg(glow: true, child: Padding(padding: const EdgeInsets.fromLTRB(30, 24, 30, 16), child: Column(children: [
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [const MascotAvatar(size: 46), const SizedBox(width: 10), RichText(text: const TextSpan(style: TextStyle(fontSize: 32, fontWeight: FontWeight.w800), children: [TextSpan(text: 'Study '), TextSpan(text: 'Lock', style: TextStyle(color: C.green))]))]),
        const Expanded(child: Center(child: Mascot(size: 230))),
        const Text('Focus on Your Studies\nBlock Distractions', textAlign: TextAlign.center, style: TextStyle(fontSize: 21, fontWeight: FontWeight.w700, height: 1.3)),
        const SizedBox(height: 14),
        Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4), decoration: BoxDecoration(color: const Color(0xCC141C16), borderRadius: BorderRadius.circular(18), border: Border.all(color: C.green.withOpacity(.25))), child: Column(children: [
          for (final r in rows) Padding(padding: const EdgeInsets.symmetric(vertical: 10), child: Row(children: [CircleAvatar(radius: 17, backgroundColor: C.ok, child: Icon(r.$1, size: 18, color: C.ink)), const SizedBox(width: 12), const Text('›  ', style: TextStyle(color: C.muted)), Text(r.$2, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600))])),
        ])),
        const SizedBox(height: 14),
        BigButton('Get Started  →', () => context.go('/login')),
        const SizedBox(height: 10),
        const DpiitFooter(),
      ]))),
    );
  }
}

// 03 Login (Continue with Google / Email)
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});
  @override
  ConsumerState<LoginScreen> createState() => _Lg();
}

class _Lg extends ConsumerState<LoginScreen> {
  bool _busy = false;
  Future<void> _google() async {
    setState(() => _busy = true);
    try {
      await ref.read(authProvider.notifier).google();
      if (mounted) await goAfterAuth(context, ref);
    } catch (e) {
      if (mounted) toast(context, e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: AppBg(glow: true, child: Padding(padding: const EdgeInsets.symmetric(horizontal: 30), child: Column(children: [
          const SizedBox(height: 40),
          RichText(text: const TextSpan(style: TextStyle(fontSize: 34, fontWeight: FontWeight.w800), children: [TextSpan(text: 'Welcome '), TextSpan(text: 'Back!', style: TextStyle(color: C.green))])),
          const Text('Sign in to continue', style: TextStyle(fontSize: 16)),
          const Expanded(child: Center(child: Mascot(size: 230))),
          SizedBox(height: 58, width: double.infinity, child: FilledButton(onPressed: _busy ? null : _google, style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: Colors.black87, disabledBackgroundColor: Colors.white70), child: _busy ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2)) : const Row(mainAxisAlignment: MainAxisAlignment.center, children: [Text('G ', style: TextStyle(color: Color(0xFF4285F4), fontSize: 22, fontWeight: FontWeight.w800)), Text('Continue with Google', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700))]))),
          const Padding(padding: EdgeInsets.symmetric(vertical: 14), child: Text('or')),
          SizedBox(height: 58, width: double.infinity, child: FilledButton.icon(onPressed: _busy ? null : () => context.push('/email'), style: FilledButton.styleFrom(backgroundColor: const Color(0xFF1C1D1E), foregroundColor: Colors.white), icon: const Icon(Icons.mail_outline), label: const Text('Continue with Email', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)))),
          const SizedBox(height: 26),
          const Text.rich(TextSpan(style: TextStyle(fontSize: 13.5, height: 1.5), children: [TextSpan(text: 'By continuing, you agree to our\n'), TextSpan(text: 'Privacy Policy', style: TextStyle(color: C.green, fontWeight: FontWeight.w700)), TextSpan(text: ' & '), TextSpan(text: 'Terms', style: TextStyle(color: C.green, fontWeight: FontWeight.w700))]), textAlign: TextAlign.center),
          const SizedBox(height: 26),
        ]))),
      );
}

// Email login / signup (signup name is used on the milestone card)
class EmailAuthScreen extends ConsumerStatefulWidget {
  const EmailAuthScreen({super.key});
  @override
  ConsumerState<EmailAuthScreen> createState() => _Em();
}

class _Em extends ConsumerState<EmailAuthScreen> {
  final _n = TextEditingController(), _e = TextEditingController(), _p = TextEditingController();
  bool _signup = false, _busy = false;
  Future<void> _go() async {
    final e = _e.text.trim(), p = _p.text;
    if (!e.contains('@') || p.length < 6 || (_signup && _n.text.trim().isEmpty)) return toast(context, 'Enter valid details (password min 6 chars)');
    setState(() => _busy = true);
    try {
      final a = ref.read(authProvider.notifier);
      _signup ? await a.register(_n.text.trim(), e, p) : await a.login(e, p);
      if (mounted) await goAfterAuth(context, ref);
    } catch (x) {
      if (mounted) toast(context, x.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(leading: BackButton(onPressed: () => context.pop())),
        body: AppBg(child: ListView(padding: const EdgeInsets.all(26), children: [
          const Center(child: Mascot(size: 110)),
          const SizedBox(height: 10),
          Center(child: Text(_signup ? 'Create account' : 'Welcome Back!', style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800))),
          const SizedBox(height: 22),
          if (_signup) ...[TextField(controller: _n, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(hintText: 'Full name')), const SizedBox(height: 12)],
          TextField(controller: _e, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(hintText: 'Email')),
          const SizedBox(height: 12),
          TextField(controller: _p, obscureText: true, decoration: const InputDecoration(hintText: 'Password')),
          const SizedBox(height: 20),
          BigButton(_busy ? 'Please wait...' : (_signup ? 'Sign up' : 'Login'), _busy ? null : _go),
          TextButton(onPressed: () => setState(() => _signup = !_signup), child: Text(_signup ? 'Already have an account? Login' : 'New here? Create account')),
        ])),
      );
}

// 04 Radar
class RadarScreen extends StatefulWidget {
  const RadarScreen({super.key});
  @override
  State<RadarScreen> createState() => _Rd();
}

class _Rd extends State<RadarScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 4))..repeat();
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Widget _dot(Color bg, String t, {Color fg = Colors.white}) => Container(width: 44, height: 44, decoration: BoxDecoration(color: bg, shape: BoxShape.circle, boxShadow: [BoxShadow(color: bg.withOpacity(.5), blurRadius: 10)]), alignment: Alignment.center, child: Text(t, style: TextStyle(color: fg, fontWeight: FontWeight.w800, fontSize: 18)));

  @override
  Widget build(BuildContext context) => Scaffold(
        body: AppBg(glow: true, child: Padding(padding: const EdgeInsets.symmetric(horizontal: 30), child: Column(children: [
          const SizedBox(height: 40),
          const Text.rich(TextSpan(style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700, height: 1.25), children: [TextSpan(text: 'Block distractions', style: TextStyle(color: C.green)), TextSpan(text: ' and\nstudy better with Study Lock')]), textAlign: TextAlign.center),
          Expanded(child: Center(child: AspectRatio(aspectRatio: 1, child: LayoutBuilder(builder: (c, k) {
            final s = k.maxWidth;
            Widget at(double x, double y, Widget w) => Positioned(left: s * x - 22, top: s * y - 22, child: w);
            return Stack(children: [
              Positioned.fill(child: AnimatedBuilder(animation: _c, builder: (_, __) => CustomPaint(painter: _RadarPainter(_c.value)))),
              Center(child: Mascot(size: s * .26)),
              at(.14, .32, _dot(const Color(0xFFE1306C), 'o')), at(.38, .14, _dot(Colors.grey, 'S')), at(.58, .06, _dot(Colors.black, 'X')),
              at(.9, .36, _dot(Colors.red, '▶')), at(.76, .78, _dot(const Color(0xFFFF4500), 'r')), at(.22, .8, _dot(const Color(0xFF1877F2), 'f')),
            ]);
          })))),
          BigButton('Get Started  →', () => context.go('/quiz/0')),
          const SizedBox(height: 14),
          const DpiitFooter(),
          const SizedBox(height: 20),
        ]))),
      );
}

class _RadarPainter extends CustomPainter {
  final double t;
  _RadarPainter(this.t);
  @override
  void paint(Canvas canvas, Size s) {
    final c = s.center(Offset.zero), r = s.width / 2;
    canvas.drawCircle(c, r, Paint()..color = const Color(0xFF06150A));
    for (var i = 1; i <= 3; i++) {
      canvas.drawCircle(c, r * i / 3, Paint()..style = PaintingStyle.stroke..color = C.green.withOpacity(.15));
    }
    final rect = Rect.fromCircle(center: c, radius: r);
    canvas.drawCircle(c, r, Paint()..shader = SweepGradient(colors: [Colors.transparent, Colors.transparent, C.green.withOpacity(.5), Colors.transparent], stops: const [0, .72, .97, 1], transform: GradientRotation(t * 2 * pi)).createShader(rect));
    canvas.drawCircle(c, r, Paint()..style = PaintingStyle.stroke..strokeWidth = 1.5..color = C.green.withOpacity(.45));
  }

  @override
  bool shouldRepaint(_RadarPainter o) => o.t != t;
}
