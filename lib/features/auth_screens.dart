import 'dart:async';
import 'dart:math';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../core/network/api_service.dart';
import '../core/providers.dart';
import '../core/theme/app_theme.dart';
import '../core/ui.dart';
import '../core/widgets.dart';
import '../services/blocker_service.dart';

/// Permissions the app needs (same list as the Permission setup screen).
const _requiredPerms = ['oemAutostart', 'battery', 'accessibility', 'usage', 'overlay', 'notificationListener', 'notifications'];

Future<bool> _allPermsGranted() async {
  for (final t in _requiredPerms) {
    try {
      if (!await Blocker.checkPermission(t)) return false;
    } catch (_) {
      return false;
    }
  }
  return true;
}

Future<void> goAfterAuth(BuildContext c, WidgetRef ref) async {
  var done = false;
  try {
    done = (await ref.read(repoProvider).getOnboarding())['completed'] == true;
  } catch (_) {}
  if (!done) {
    if (c.mounted) c.go('/coach'); // new user: questions + permissions
    return;
  }
  // Old account (e.g. reinstall): questions are already saved, but Android reset the permissions -> show Permission setup again.
  final ok = await _allPermsGranted();
  if (c.mounted) c.go(ok ? '/home' : '/permissions?setup=1');
}

// Splash: mascot only
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});
  @override
  ConsumerState<SplashScreen> createState() => _Sp();
}

class _Sp extends ConsumerState<SplashScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..forward();
  @override
  void initState() {
    super.initState();
    ref.read(installedAppsProvider); // preload real app icons for the next screens
    _go();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Future<void> _go() async {
    await Future.delayed(const Duration(milliseconds: 1500));
    var ok = await ref.read(authProvider.notifier).restore();
    if (!ok) ok = await ref.read(authProvider.notifier).autoLogin(); // reinstall: find the old account by itself, no set-up again
    if (!mounted) return;
    if (!ok && ref.read(prefsProvider).getBool('suspended') == true) return context.go('/suspended'); // admin suspended this ID
    ok ? await goAfterAuth(context, ref) : context.go('/radar');
  }

  @override
  Widget build(BuildContext context) => Scaffold(body: AppBg(strong: true, child: Center(child: FadeTransition(opacity: _c, child: ScaleTransition(scale: Tween(begin: .85, end: 1.0).animate(CurvedAnimation(parent: _c, curve: Curves.easeOutBack)), child: const Mascot(size: 150))))));
}

// Radar intro + "Welcome" bottom sheet
class RadarScreen extends ConsumerStatefulWidget {
  const RadarScreen({super.key});
  @override
  ConsumerState<RadarScreen> createState() => _Rd();
}

class _Rd extends ConsumerState<RadarScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 6))..repeat();
  Timer? _t;
  int _msg = 0;
  static const _msgs = ['Your privacy matters to us', 'We never sell your data'];
  // package, angle (deg clockwise from top), radius fraction
  static const _apps = [
    ('com.instagram.android', 262.0, .8), ('com.google.android.youtube', 84.0, .8), ('com.facebook.katana', 215.0, .72),
    ('com.reddit.frontpage', 140.0, .62), ('com.snapchat.android', 318.0, .55), ('com.twitter.android', 20.0, .78),
  ];

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(milliseconds: 2600), (_) => setState(() => _msg = (_msg + 1) % _msgs.length));
    // after "log out -> use another Gmail": open the Google picker sheet straight away
    final p = ref.read(prefsProvider);
    if (p.getBool('open_welcome') == true) {
      p.remove('open_welcome');
      WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) _welcome(); });
    }
  }

  @override
  void dispose() {
    _c.dispose();
    _t?.cancel();
    super.dispose();
  }

  Future<void> _checking(Future<void> Function() job) async {
    Navigator.of(context).pop(); // welcome sheet
    showModalBottomSheet(
      context: context, isDismissible: false, enableDrag: false, backgroundColor: const Color(0xFF1A1B1A),
      constraints: const BoxConstraints(maxWidth: double.infinity),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (_) => const SizedBox(height: 300, width: double.infinity, child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        SizedBox(width: 44, height: 44, child: CircularProgressIndicator(color: C.green, strokeWidth: 4)), SizedBox(height: 40),
        Text('Checking for previous data...', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)), SizedBox(height: 8),
        Text("Hang tight! This won't take long.", style: TextStyle(color: C.muted, fontSize: 16)),
      ])),
    );
    try {
      await job();
      if (!mounted) return;
      Navigator.of(context).pop(); // checking sheet
      await goAfterAuth(context, ref);
    } catch (e) {
      if (!mounted) return;
      Navigator.of(context).pop();
      if (e is ApiException && e.code == 'SUSPENDED') return context.go('/suspended');
      toast(context, e.toString());
    }
  }

  void _welcome() {
    showModalBottomSheet(
      context: context, backgroundColor: const Color(0xFF1A1B1A), isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (c) => SafeArea(child: Padding(padding: const EdgeInsets.fromLTRB(22, 12, 22, 16), child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 60, height: 5, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(3))),
        const SizedBox(height: 40),
        const FittedBox(fit: BoxFit.scaleDown, child: Text('Welcome to Study Shield!', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800))),
        const SizedBox(height: 28),
        SizedBox(height: 56, width: double.infinity, child: FilledButton(onPressed: () => _checking(() => ref.read(authProvider.notifier).google()), style: FilledButton.styleFrom(backgroundColor: const Color(0xFFF6FFF0), foregroundColor: Colors.black), child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [GoogleG(size: 22), SizedBox(width: 12), Text('Continue with Google', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700))]))),
        const SizedBox(height: 12),
        BigButton('Skip & continue', () => _checking(() => ref.read(authProvider.notifier).guest()), kind: 3),
        TextButton(onPressed: () { Navigator.pop(c); context.push('/email'); }, child: const Text('Use email instead', style: TextStyle(color: C.muted))),
        const SizedBox(height: 6),
        const Text('By continuing, you have read and agree to our', style: TextStyle(color: C.muted, fontSize: 13.5)),
        const Text('Privacy Policy', style: TextStyle(color: C.muted, fontSize: 13.5, decoration: TextDecoration.underline)),
      ]))),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: AppBg(strong: true, child: Padding(padding: const EdgeInsets.symmetric(horizontal: 24), child: Column(children: [
          const SizedBox(height: 36),
          const Text.rich(TextSpan(style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700, height: 1.25), children: [TextSpan(text: 'Block distractions', style: TextStyle(color: Color(0xFF7ED957))), TextSpan(text: ' and\nstudy better with Study Shield')]), textAlign: TextAlign.center),
          Expanded(child: Center(child: AspectRatio(aspectRatio: 1, child: AnimatedBuilder(animation: _c, builder: (_, __) => LayoutBuilder(builder: (ctx, k) {
            final s = k.maxWidth, sweep = _c.value * 360;
            final kids = <Widget>[
              Positioned.fill(child: CustomPaint(painter: _RadarPainter(_c.value))),
              Center(child: Mascot(size: s * .22)),
            ];
            for (final a in _apps) {
              final rad = a.$2 * pi / 180, r = s / 2 * a.$3;
              final delta = (sweep - a.$2) % 360;
              final live = delta > 270 || delta < 6;
              Widget icon = BrandIcon(a.$1, size: 46, bundled: true);
              if (!live) {
                icon = Stack(alignment: Alignment.center, children: [
                  Opacity(opacity: .45, child: ColorFiltered(colorFilter: const ColorFilter.matrix([.33, .33, .33, 0, 0, .33, .33, .33, 0, 0, .33, .33, .33, 0, 0, 0, 0, 0, 1, 0]), child: icon)),
                  const Icon(Icons.block, color: Colors.white70, size: 30),
                ]);
              }
              kids.add(Positioned(left: s / 2 + r * sin(rad) - 23, top: s / 2 - r * cos(rad) - 23, child: icon));
            }
            return Stack(children: kids);
          }))))),
          BigButton('Get Started', _welcome, kind: 1),
          const SizedBox(height: 16),
          SizedBox(height: 22, child: AnimatedSwitcher(duration: const Duration(milliseconds: 400), child: Row(key: ValueKey(_msg), mainAxisAlignment: MainAxisAlignment.center, children: [Text(_msgs[_msg], style: const TextStyle(color: C.muted, fontSize: 14)), const SizedBox(width: 6), const Icon(Icons.favorite, size: 14, color: C.ok)]))),
          const SizedBox(height: 12),
        ]))),
      );
}

class _RadarPainter extends CustomPainter {
  final double t;
  _RadarPainter(this.t);
  @override
  void paint(Canvas canvas, Size s) {
    final c = s.center(Offset.zero), r = s.width / 2;
    final rect = Rect.fromCircle(center: c, radius: r);
    canvas.drawCircle(c, r, Paint()..shader = const RadialGradient(colors: [Color(0xFF161B17), Color(0xFF060806)]).createShader(rect));
    final ring = Paint()..style = PaintingStyle.stroke..color = Colors.white.withValues(alpha: .07);
    for (var i = 1; i <= 3; i++) {
      canvas.drawCircle(c, r * i / 4 + r / 4, ring);
    }
    canvas.drawLine(Offset(c.dx - r, c.dy), Offset(c.dx + r, c.dy), ring);
    canvas.drawLine(Offset(c.dx, c.dy - r), Offset(c.dx, c.dy + r), ring);
    final th = t * 2 * pi - pi / 2;
    canvas.drawCircle(c, r, Paint()..shader = SweepGradient(colors: [Colors.transparent, Colors.transparent, const Color(0xFF7ED957).withValues(alpha: .45), Colors.transparent], stops: const [0, .78, .995, 1], transform: GradientRotation(th)).createShader(rect));
    canvas.drawLine(c, Offset(c.dx + r * cos(th), c.dy + r * sin(th)), Paint()..color = const Color(0xFFBDF5A0)..strokeWidth = 2);
    canvas.drawCircle(c, r, Paint()..style = PaintingStyle.stroke..color = Colors.white.withValues(alpha: .1));
  }

  @override
  bool shouldRepaint(_RadarPainter o) => o.t != t;
}

// Coach: "Hi, <name>!"
class CoachScreen extends ConsumerWidget {
  const CoachScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = ('${ref.watch(authProvider)?['name'] ?? 'Hero'}').split(' ').first;
    return Scaffold(
      body: AppBg(plain: true, child: Padding(padding: const EdgeInsets.fromLTRB(22, 0, 22, 28), child: Column(children: [
        const Spacer(),
        Bubble([["Hi, $name! I'm your Study Shield focus coach!", false]], fs: 21, center: true),
        CustomPaint(size: const Size(24, 14), painter: _Tail()),
        const SizedBox(height: 4),
        const MascotAvatar(size: 112),
        const Spacer(),
        BigButton('Continue', () => context.go('/quiz/0'), kind: 1),
      ]))),
    );
  }
}

class _Tail extends CustomPainter {
  @override
  void paint(Canvas c, Size s) => c.drawPath((Path()..moveTo(0, 0)..lineTo(s.width, 0)..lineTo(s.width / 2, s.height)..close()), Paint()..color = const Color(0xFF262826));
  @override
  bool shouldRepaint(_) => false;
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
      if (mounted && x is ApiException && x.code == 'SUSPENDED') {
        context.go('/suspended');
      } else if (mounted) {
        toast(context, x.toString());
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(leading: BackButton(onPressed: () => context.pop())),
        body: AppBg(plain: true, child: ListView(padding: const EdgeInsets.all(26), children: [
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

/// Shown when the admin has suspended this Gmail / account.
class SuspendedScreen extends ConsumerWidget {
  const SuspendedScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => PopScope(
        canPop: false,
        child: Scaffold(
          body: AppBg(plain: true, child: Padding(padding: const EdgeInsets.symmetric(horizontal: 28), child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            const Mascot(size: 110),
            const SizedBox(height: 26),
            const Icon(Icons.block, size: 54, color: Color(0xFFFF6B6B)),
            const SizedBox(height: 14),
            const Text('Your ID is suspended', textAlign: TextAlign.center, style: TextStyle(fontSize: 27, fontWeight: FontWeight.w800)),
            const SizedBox(height: 10),
            const Text('This account cannot use Study Shield right now. If you think this is a mistake, please contact support.', textAlign: TextAlign.center, style: TextStyle(color: C.muted, fontSize: 15, height: 1.4)),
            const SizedBox(height: 30),
            BigButton('Use another account', () async {
              await ref.read(prefsProvider).remove('suspended');
              await ref.read(authProvider.notifier).logout(anotherGmail: true);
              if (context.mounted) context.go('/radar');
            }, kind: 1),
          ]))),
        ),
      );
}