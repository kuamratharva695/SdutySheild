import 'dart:async';
import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import '../core/restricted_guide.dart';
import '../core/guide_anim.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../core/providers.dart';
import '../core/theme/app_theme.dart';
import '../core/ui.dart';
import '../core/widgets.dart';
import '../services/blocker_service.dart';
import '../services/voice_service.dart';

class PermissionWizardScreen extends StatefulWidget {
  /// true = opened right after login (reinstall): when all permissions are granted it goes to Home.
  final bool setup;
  const PermissionWizardScreen({super.key, this.setup = false});
  @override
  State<PermissionWizardScreen> createState() => _PermissionWizardScreenState();
}

class _PermissionWizardScreenState extends State<PermissionWizardScreen>
    with WidgetsBindingObserver {
  // Same order as the onboarding steps: auto-start, background, accessibility, usage, overlay, device & app notifications
  // Overlay FIRST: the floating video guide on top of Android Settings needs 'Display over other apps'.
  static const _mandatory = <String>['overlay', 'oemAutostart', 'battery', 'accessibility', 'usage', 'notificationListener', 'notifications'];
  static const _names = <String, String>{
    'notifications': 'Notifications',
    'notificationListener': 'Device & app notifications',
    'overlay': 'Display over other apps',
    'usage': 'Usage access',
    'accessibility': 'Accessibility',
    'battery': 'Unrestricted battery',
    'oemAutostart': 'Auto-start and background protection',
  };
  final Set<String> _completed = {};
  Timer? _poll;
  int _active = 0;
  bool _left = false;
  // Restricted settings (sideloaded / reinstalled app): 1) tap Study Shield once in Accessibility -> Android shows "App was denied access"
  // 2) App info -> 3 dots -> Allow restricted settings  3) Accessibility again -> now the switch works.
  bool _restrictedOk = true, _trigOpened = false, _trigDone = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
    _poll = Timer.periodic(const Duration(milliseconds: 800), (_) => _refresh());
  }

  @override
  void dispose() {
    _poll?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      Blocker.hideGuide();
      if (_trigOpened) {
        _trigOpened = false;
        if (mounted) setState(() => _trigDone = true); // Android has now shown the "denied" box once -> the 3 dots exist in App info
      }
      _refresh();
    }
  }

  Future<void> _refresh() async {
    final r = await Blocker.checkPermission('restricted');
    if (mounted && r != _restrictedOk) setState(() => _restrictedOk = r);
    for (var i = 0; i < _mandatory.length; i++) {
      final type = _mandatory[i];
      final granted = await Blocker.checkPermission(type);
      if (!mounted) return;
      if (granted && !_completed.contains(type)) {
        setState(() => _completed.add(type));
        HapticFeedback.mediumImpact();
      }
      if (granted) continue;
      if (_active != i) setState(() => _active = i);
      return;
    }
    if (_active != _mandatory.length) setState(() => _active = _mandatory.length);
    if (widget.setup && !_left) {
      _left = true;
      await Future.delayed(const Duration(milliseconds: 700));
      if (mounted) context.go('/home');
    }
  }

  bool _needsUnlock(String type) => !_restrictedOk && (type == 'accessibility' || type == 'notificationListener');

  Future<void> _allow(String type) async {
    if (_needsUnlock(type)) {
      if (!_trigDone) {
        _trigOpened = true; // step 1: open Accessibility + video (tap Study Shield Blocker once)
        await _openWithGuide('restrictedTrigger', open: 'accessibility');
      } else {
        await _openWithGuide('restricted', open: 'appInfo'); // step 2: App info + video (3 dots -> Allow restricted settings)
      }
      return;
    }
    await _openWithGuide(type); // step 3 / normal: the permission page + video
  }

  String _buttonText(String type) {
    if (_completed.contains(type)) return 'Completed';
    if (_needsUnlock(type)) return _trigDone ? 'Open App Info' : 'Allow Permission';
    return 'Allow Permission';
  }

  String? _hint(String type) {
    if (!_needsUnlock(type)) return null;
    return _trigDone
        ? 'Step 2: open App Info, tap the 3 dots, choose "Allow restricted settings". Then come back and tap Allow again.'
        : 'Step 1: in Accessibility tap "Study Shield Blocker" once. Android will say "App was denied access": tap Close and come back.';
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Permission setup'), backgroundColor: Colors.transparent),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Step ${(_active + 1).clamp(1, _mandatory.length)} of ${_mandatory.length}',
              style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          for (var i = 0; i < _mandatory.length; i++)
            Card(
              color: i == _active ? const Color(0xFF1E2A20) : const Color(0xFF171717),
              child: ExpansionTile(
                initiallyExpanded: i == _active,
                key: PageStorageKey(_mandatory[i]),
                leading: Icon(_completed.contains(_mandatory[i])
                    ? Icons.check_circle
                    : (i == _active ? Icons.radio_button_checked : Icons.radio_button_unchecked),
                    color: _completed.contains(_mandatory[i]) ? C.ok : C.muted),
                title: Text(_names[_mandatory[i]]!),
                subtitle: i == _active ? const Text('Great! Complete this step next') : null,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(_why(_mandatory[i]), style: const TextStyle(height: 1.35)),
                      const SizedBox(height: 12),
                      if (_mandatory[i] == 'accessibility')
                        Card(
                          child: ExpansionTile(
                            title: const Text('Installed from APK / Restricted Settings?'),
                            children: [
                              const ListTile(title: Text('App Info -> ⋮ -> Allow restricted settings')),
                              TextButton(
                                onPressed: () => _openWithGuide('restricted', open: 'appInfo'),
                                child: const Text('Open App Info'),
                              ),
                            ],
                          ),
                        ),
                      if (_mandatory[i] == 'oemAutostart')
                        TextButton(
                          onPressed: () async {
                            await Blocker.setOemAutostartEnabled(true);
                            await _refresh();
                          },
                          child: const Text('I\'ve Enabled It'),
                        ),
                      if (_hint(_mandatory[i]) != null && !_completed.contains(_mandatory[i]))
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Text(_hint(_mandatory[i])!, style: const TextStyle(color: Color(0xFFFFC857), height: 1.35)),
                        ),
                      ElevatedButton(
                        onPressed: _completed.contains(_mandatory[i])
                            ? null
                            : () => _allow(_mandatory[i]),
                        child: Text(_buttonText(_mandatory[i])),
                      ),
                      if (_needsUnlock(_mandatory[i]) && _trigDone && !_completed.contains(_mandatory[i]))
                        TextButton(
                          onPressed: () => setState(() => _trigDone = false),
                          child: const Text('3 dots not showing? Start again from step 1'),
                        ),
                    ]),
                  ),
                ],
              ),
            ),
          if (widget.setup)
            TextButton(onPressed: () => context.go('/home'), child: const Text('Skip for now')),
        ],
      ),
    ),
  );

  static String _why(String type) => switch (type) {
        'notifications' => 'Distracting apps aur focus alerts ke liye.',
        'notificationListener' => 'Device & app notifications: distracting apps ki notifications study time mein chup karane ke liye.',
        'overlay' => 'Blocked app ke upar turant warning screen dikhane ke liye.',
        'usage' => 'Distracting apps ko foreground mein detect karne ke liye.',
        'accessibility' => 'App, website, Shorts/Reels aur Strict Lock ko reliably protect karne ke liye.',
        'battery' => 'Focus timer aur blocking service ko Android/OEM se band hone se bachane ke liye.',
        'oemAutostart' => 'Xiaomi, Samsung, Vivo, Oppo aur dusre phones par background protection ke liye.',
        _ => 'Study Shield protection ke liye.',
      };
}

/// Floating guide shown on top of Android Settings: small looping video (res/raw/<video>.mp4) + the exact taps.
/// Key = permission type. If the video file is not added yet, only the steps are shown.
class _Guide {
  final String video, title;
  final List<String> steps;
  const _Guide(this.video, this.title, this.steps);
}

const _guides = <String, _Guide>{
  // Video guides only for: Accessibility, App info (restricted settings) and Device & app notifications.
  // Step 1: tap Study Shield Blocker once inside Accessibility, so Android shows "App was denied access" (this unlocks the 3 dots in App info)
  'restrictedTrigger': _Guide('guide_restricted_a', 'Accessibility', ['Tap "Downloaded apps"', 'Tap "Study Shield Blocker" and turn its switch ON', 'Box "App was denied access" appears: tap Close, then come back']),
  // Step 2: App info -> 3 dots -> Allow restricted settings
  'restricted': _Guide('guide_restricted', 'App info', ['Tap the 3 dots (top right)', 'Tap "Allow restricted settings"', 'Confirm, then come back']),
  // Step 3: Accessibility again, now the switch works
  'accessibility': _Guide('guide_accessibility', 'Accessibility', ['Tap "Downloaded apps"', 'Tap "Study Shield Blocker"', 'Turn it ON and tap "Allow"']),
  'notificationListener': _Guide('guide_notifications', 'Device & app notifications', ['Tap "Study Shield"', 'Turn it ON and tap "Allow"', 'Come back']),
};

/// Shows the floating guide (when allowed) and then opens the Android page.
/// [perm] = permission type, [open] = what to open (the same, or 'appInfo' for restricted settings).
Future<void> _openWithGuide(String perm, {String? open}) async {
  final g = _guides[perm];
  if (g != null) await Blocker.showGuide(video: g.video, title: g.title, steps: g.steps);
  await Blocker.openPermission(open ?? perm);
}

class _Step {
  final List<List<Object>> bubble;
  final String row, perm, next, why, foot;
  const _Step(this.bubble, this.row, this.perm, this.next, this.why, this.foot);
}

const _steps = <String, _Step>{
  'overlay': _Step([['First, allow ', false], ['display over other apps', true], [' so I can show you a small video guide on the next steps.', false]], 'Display over other apps', 'overlay', '/perm/restricted', 'This lets Study Shield show a small help video on top of Android Settings, and later the Blocked screen on top of distracting apps.', 'dpiit'),
  // FIRST step: unlock "restricted settings" in App info (Android greys out Accessibility / notification access for apps installed from a file)
  'restricted': _Step([['First, ', false], ['unlock restricted settings', true], [' so Android lets Study Shield work.', false]], 'Open App Info', 'restricted', '/perm/autostart', 'Android hides some switches (Accessibility, notification access) for apps installed from a file. First tap Study Shield once in Accessibility, then open App info, tap the 3 dots and choose Allow restricted settings.', 'privacy'),
  'autostart': _Step([['To keep ', false], ['Study Shield running', true], [' in the background, allow auto-start.', false]], 'Auto-start permission', 'oemAutostart', '/perm/background', 'Auto-start lets Study Shield start again after a restart, so your focus timer and blocking keep working.', 'privacy'),
  'background': _Step([['To keep the ', false], ['focus timer', true], [' running, we need background access.', false]], 'Background permission', 'battery', '/perm/accessibility', 'Background access stops Android from killing your focus timer.', 'privacy'),
  'accessibility': _Step([['To ', false], ['block distracting apps', true], [', we need accessibility access.', false]], 'Accessibility permission', 'accessibility', '/perm/usage', 'Accessibility lets Study Shield detect a blocked app, Reels/Shorts and protect Settings during Strict mode. It never reads your messages or passwords.', 'privacy'),
  'usage': _Step([['To ', false], ['find your distracting apps', true], [', we need usage access.', false]], 'Usage permission', 'usage', '/perm/notifylistener', 'Usage access lets Study Shield see which app is open, so it can block distracting apps and apply daily limits.', 'google'),
  'notifylistener': _Step([['To ', false], ['silence distracting notifications', true], [', we need device & app notifications access.', false]], 'Device & app notifications', 'notificationListener', '/gift', 'Device & app notifications access lets Study Shield hide notifications of the apps you block while you study. It only reads which app sent a notification to hide it.', 'privacy'),
};

class PermStepScreen extends StatefulWidget {
  final String step;
  const PermStepScreen({super.key, required this.step});
  @override
  State<PermStepScreen> createState() => _Ps();
}

class _Ps extends State<PermStepScreen> with WidgetsBindingObserver {
  _Step get s => _steps[widget.step]!;
  static const List<List<Object>> _bubbleA = [['First, open ', false], ['Accessibility', true], [' and tap Study Shield Blocker once, so Android unlocks the next step.', false]];
  static const List<List<Object>> _bubbleB = [['Now ', false], ['unlock restricted settings', true], [' in App Info so Android lets Study Shield work.', false]];
  bool _saved = false, _ok = false, _sideload = false, _opened = false, _guided = false, _went = false;
  // 'restricted' step only: 0 = first tap Study Shield once inside Accessibility (so Android shows the 3-dots option), 1 = App info -> 3 dots -> Allow restricted settings
  int _phase = 0;
  Timer? _poll;
  static const _titles = {
    'restricted': 'Allow restricted settings in App info',
    'autostart': 'Allow auto-start so Study Shield keeps running',
    'usage': 'Allow usage permission to find your phone usage',
    'accessibility': 'Allow accessibility to block distracting apps',
    'overlay': 'Allow display over other apps to show the Blocked screen',
    'background': 'Allow background access to keep your timer running',
    'notifylistener': 'Allow device & app notifications to silence distracting apps',
  };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _restoreSaved();
    _check();
    Blocker.isSideloaded().then((v) {
      if (mounted) setState(() => _sideload = v);
    });
    // Auto-detect: keep checking; the next step opens by itself as soon as this one is granted.
    _poll = Timer.periodic(const Duration(milliseconds: 700), (_) => _check());
  }

  @override
  void dispose() {
    _poll?.cancel();
    Blocker.hideGuide();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState st) {
    if (st == AppLifecycleState.resumed) {
      Blocker.hideGuide(); // back in the app: the floating guide is not needed any more
      _onResume();
    }
  }

  static const _allPerms = ['restricted', 'oemAutostart', 'battery', 'accessibility', 'usage', 'overlay', 'notificationListener', 'notifications'];

  /// Saves what the user has allowed to the server (same Gmail later = not asked again).
  Future<void> _savePerms() async {
    try {
      final granted = <String>[];
      for (final p in _allPerms) {
        if (await Blocker.checkPermission(p)) granted.add(p);
      }
      await ProviderScope.containerOf(context, listen: false).read(repoProvider).savePermissions(granted);
    } catch (_) {}
  }

  /// Auto-start cannot be read from Android. If the server remembers that this Gmail allowed it, count it as done.
  Future<void> _restoreSaved() async {
    if (widget.step != 'autostart') return;
    try {
      final saved = await ProviderScope.containerOf(context, listen: false).read(repoProvider).savedPermissions();
      if (saved.contains('oemAutostart')) {
        await Blocker.setOemAutostartEnabled(true);
        await _check();
      }
    } catch (_) {}
  }

  /// Back from Android settings: re-check right away. If still not allowed on Accessibility, open the guided fix once.
  Future<void> _onResume() async {
    // Auto-start cannot be read from Android: once the user has been to its page and comes back, count it as done.
    if (widget.step == 'autostart' && _opened) await Blocker.setOemAutostartEnabled(true);
    await _check();
    // Back from Accessibility (phase 0): the 3-dots option now exists in App info, so show phase 1.
    if (mounted && !_ok && widget.step == 'restricted' && _phase == 0 && _opened) {
      _opened = false;
      setState(() => _phase = 1);
      return;
    }
    if (!mounted || _ok || !_opened || _guided || widget.step != 'accessibility') return;
    _guided = true;
    _fix();
  }

  /// Done ONLY when Android says restricted settings are allowed (checked in the native code). Nothing is stored, so it never skips by itself.
  Future<bool> _restrictedDone() => Blocker.checkPermission('restricted');

  Future<void> _check() async {
    if (!mounted || _went) return;
    final ok = s.perm == 'restricted' ? await _restrictedDone() : await Blocker.checkPermission(s.perm);
    if (!mounted || _went) return;
    if (ok != _ok) setState(() => _ok = ok);
    if (ok && !_saved) {
      _saved = true;
      _savePerms();
    }
    if (ok) _advance();
  }

  /// Moves on only while the app is on screen (Android freezes timers/navigation while Settings is in front).
  /// If that is not possible, the "Continue" button and the resume handler still move on.
  void _advance() {
    if (_went) return;
    if (WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) return;
    _went = true;
    _poll?.cancel();
    Future.delayed(const Duration(milliseconds: 450), () {
      if (mounted) context.go(s.next);
    });
  }

  void _continue() {
    _went = true;
    _poll?.cancel();
    context.go(s.next);
  }

  void _safe() => showDialog(context: context, builder: (d) => AlertDialog(backgroundColor: const Color(0xFF1A1B1A), title: const Text('Is it safe?'), content: Text('${s.why}\n\nStudy Shield only uses this to block the apps YOU choose while you study. You can turn it off any time in Android Settings.'), actions: [TextButton(onPressed: () => Navigator.pop(d), child: const Text('OK'))]));

  void _sheet() {
    final bullets = ['We never sell data we get from permissions.', s.why, 'We use it only to block distracting apps while you study.'];
    showModalBottomSheet(
      context: context, backgroundColor: const Color(0xFF1A1B1A), isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (c) => _TypedSheet(
        title: _titles[widget.step]!, bullets: bullets, onSafe: _safe,
        onAllow: () {
          Navigator.pop(c);
          _allow();
        },
      ),
    );
  }

  Future<void> _allow() async {
    _opened = true;
    if (widget.step == 'restricted' && _phase == 0) {
      // Phase 0: open Accessibility so the user taps Study Shield once. That tap makes Android show "Allow restricted settings" in App info.
      await _openWithGuide('restrictedTrigger', open: 'accessibility');
      return;
    }
    // Opens this app's own permission page directly (works on every phone brand).
    // floating video guide on top of Settings, then this app's own permission / App info page
    await _openWithGuide(s.perm, open: s.perm == 'restricted' ? 'appInfo' : null);
  }

  void _fix() => context.push('/perm/fix');

  @override
  Widget build(BuildContext context) {
    final idx = _steps.keys.toList().indexOf(widget.step);
    final restricted = widget.step == 'accessibility';
    final unlockStep = widget.step == 'restricted';
    return Scaffold(
      body: AppBg(plain: true, child: Padding(padding: const EdgeInsets.fromLTRB(22, 16, 22, 28), child: Column(children: [
        Row(children: [
          Expanded(child: ClipRRect(borderRadius: BorderRadius.circular(4), child: LinearProgressIndicator(value: (idx + 1) / _steps.length * .9, minHeight: 8, backgroundColor: const Color(0xFF2A2B2C), color: const Color(0xFF7ED957)))),
          const VoiceToggle(),
          if (!unlockStep) TextButton(onPressed: _continue, child: const Text('Skip', style: TextStyle(color: C.muted))),
        ]),
        Expanded(child: LayoutBuilder(builder: (context, box) => SingleChildScrollView(child: ConstrainedBox(constraints: BoxConstraints(minHeight: box.maxHeight), child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Row(children: [const MascotAvatar(size: 64), const SizedBox(width: 10), Expanded(child: Bubble(unlockStep ? (_phase == 0 ? _bubbleA : _bubbleB) : s.bubble, fs: 17))]),
        const SizedBox(height: 26),
        Container(padding: const EdgeInsets.fromLTRB(20, 10, 12, 10), decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(20)), child: Row(children: [
          Expanded(child: Padding(padding: const EdgeInsets.only(right: 12), child: Text(unlockStep ? (_phase == 0 ? 'Open Accessibility' : 'Open App Info') : s.row, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, height: 1.25)))),
          ConstrainedBox(constraints: const BoxConstraints(minWidth: 108), child: FilledButton(
            onPressed: _ok ? null : (unlockStep ? _allow : _sheet),
            style: FilledButton.styleFrom(minimumSize: const Size(108, 46), padding: const EdgeInsets.symmetric(horizontal: 18), tapTargetSize: MaterialTapTargetSize.shrinkWrap, backgroundColor: const Color(0xFFF6FFF0), foregroundColor: C.ink, disabledBackgroundColor: C.ok, disabledForegroundColor: C.ink),
            child: FittedBox(fit: BoxFit.scaleDown, child: Text(_ok ? 'Allowed ✓' : 'Allow', maxLines: 1, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16))),
          )),
        ])),
        if (unlockStep && !_ok && _phase == 0) Padding(padding: const EdgeInsets.only(top: 14), child: const GuideAnim('guide_restricted_a')),
        if (unlockStep && !_ok && _phase == 1) ...[
          const Padding(padding: EdgeInsets.only(top: 14), child: RestrictedGuide()),
          TextButton(onPressed: () => setState(() => _phase = 0), child: const Text('3 dots not showing? Go back to step 1', style: TextStyle(color: Color(0xFF7ED957)))),
        ],
        if (restricted && !_ok) const Padding(padding: EdgeInsets.only(top: 14), child: GuideAnim('guide_accessibility')),
        if (_ok) Padding(padding: const EdgeInsets.only(top: 14), child: BigButton('Continue →', _continue, kind: 1)),
        if (restricted && _sideload && !_ok) Container(
          margin: const EdgeInsets.only(top: 12), padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: const Color(0xFF2A2412), borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0xFFFFB020).withValues(alpha: .6))),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Heads up: this app was installed from a file', style: TextStyle(fontWeight: FontWeight.w700, color: Color(0xFFFFC857))),
            const SizedBox(height: 6),
            const Text('Android may block Accessibility with "App was denied access". Use the guided fix, it takes one minute.', style: TextStyle(fontSize: 13.5, color: Color(0xFFE8DDB5), height: 1.35)),
            const SizedBox(height: 8),
            Align(alignment: Alignment.centerRight, child: TextButton(onPressed: _fix, child: const Text('Show me the fix', style: TextStyle(color: Color(0xFFFFC857), fontWeight: FontWeight.w700)))),
          ]),
        ),
        if (restricted && !_ok) TextButton(onPressed: _fix, child: const Text('Setting greyed out?', style: TextStyle(color: Color(0xFF7ED957)))),
        const SizedBox(height: 20),
        if (s.foot == 'privacy' || s.foot == 'dpiit') const Text('Your privacy matters to us 💚', style: TextStyle(color: C.muted)),
        if (s.foot == 'google') const Text('Your data stays on your phone and our secure server.', style: TextStyle(color: C.muted), textAlign: TextAlign.center),
        ]))))),
        InkWell(borderRadius: BorderRadius.circular(27), onTap: _safe, child: Container(height: 54, padding: const EdgeInsets.symmetric(horizontal: 18), decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(27)), child: const Row(children: [CircleAvatar(radius: 13, backgroundColor: Color(0xFF3A3A3C), child: Text('?', style: TextStyle(color: Colors.black, fontWeight: FontWeight.w800))), SizedBox(width: 12), Expanded(child: Text('Why these permissions?', style: TextStyle(color: C.muted, fontSize: 16))), Icon(Icons.chevron_right, color: C.muted)]))),
      ]))),
    );
  }
}

/// Bottom sheet: title and points are typed word by word and read aloud.
class _TypedSheet extends StatefulWidget {
  final String title;
  final List<String> bullets;
  final VoidCallback onSafe, onAllow;
  const _TypedSheet({required this.title, required this.bullets, required this.onSafe, required this.onAllow});
  @override
  State<_TypedSheet> createState() => _TsState();
}

class _TsState extends State<_TypedSheet> {
  Timer? _t;
  int _n = 0;
  late final List<List<String>> _w = [for (final x in [widget.title, ...widget.bullets]) x.split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList()];

  @override
  void initState() {
    super.initState();
    Voice.speak([widget.title, ...widget.bullets].join('. '), this);
    final total = _w.fold<int>(0, (a, b) => a + b.length);
    _t = Timer.periodic(const Duration(milliseconds: 150), (t) {
      if (_n >= total) return t.cancel();
      setState(() => _n++);
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    Voice.stopFor(this);
    super.dispose();
  }

  String _shown(int line) {
    var left = _n;
    for (var i = 0; i < line; i++) {
      left -= _w[i].length;
    }
    if (left <= 0) return '';
    return _w[line].take(left).join(' ');
  }

  Widget _typed(int line, TextStyle st) => Stack(children: [Opacity(opacity: 0, child: Text(_w[line].join(' '), style: st)), Text(_shown(line), style: st)]);

  @override
  Widget build(BuildContext context) => SafeArea(child: Padding(padding: const EdgeInsets.fromLTRB(22, 12, 22, 16), child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Center(child: Container(width: 60, height: 5, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(3)))),
        const SizedBox(height: 26),
        _typed(0, const TextStyle(fontSize: 24, fontWeight: FontWeight.w700, height: 1.25)),
        const SizedBox(height: 18),
        InkWell(borderRadius: BorderRadius.circular(22), onTap: widget.onSafe, child: Container(height: 54, padding: const EdgeInsets.symmetric(horizontal: 14), decoration: BoxDecoration(color: const Color(0xFF1F2A1F), borderRadius: BorderRadius.circular(22)), child: const Row(children: [CircleAvatar(radius: 13, backgroundColor: C.ok, child: Text('?', style: TextStyle(color: C.ink, fontWeight: FontWeight.w800))), SizedBox(width: 12), Expanded(child: Text('Is it safe to give this permission?', style: TextStyle(color: Color(0xFF7ED957), fontSize: 16))), Icon(Icons.chevron_right, color: Color(0xFF7ED957))]))),
        const SizedBox(height: 14),
        for (var i = 0; i < widget.bullets.length; i++)
          Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.auto_awesome, size: 18, color: Colors.white38), const SizedBox(width: 14),
            Expanded(child: _typed(i + 1, const TextStyle(fontSize: 16, color: Color(0xFFD0D0D3), height: 1.3))),
          ])),
        const SizedBox(height: 10),
        BigButton('Allow', widget.onAllow, kind: 1),
        const SizedBox(height: 12),
        const Center(child: Text('Your privacy matters to us 💚', style: TextStyle(color: C.muted))),
      ]))));
}

/// Guided fix for Android's "App was denied access / Restricted setting". Every step is typed and spoken.
class RestrictedGuideScreen extends StatefulWidget {
  const RestrictedGuideScreen({super.key});
  @override
  State<RestrictedGuideScreen> createState() => _Rg();
}

class _Rg extends State<RestrictedGuideScreen> with WidgetsBindingObserver {
  int _i = 0;
  bool _went = false;
  Timer? _poll;
  // text, button label, action ('' = just next)
  static const _steps = [
    ('Step one. Tap Open Accessibility. Choose Downloaded apps, then tap Study Shield Blocker.', 'Open Accessibility', 'accessibility'),
    ('You will see App was denied access. That is normal. Tap Close, and come back to this screen.', 'I saw the message', ''),
    ('Step two. Tap Open App info. Tap the three dots at the top right, then choose Allow restricted settings.', 'Open App info', 'appInfo'),
    ('Last step. Open Accessibility again, tap Study Shield Blocker, and turn it on. I will move ahead by myself.', 'Open Accessibility', 'accessibility'),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _poll = Timer.periodic(const Duration(milliseconds: 700), (_) => _check());
  }

  @override
  void dispose() {
    _poll?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState st) {
    if (st == AppLifecycleState.resumed) _check();
  }

  Future<void> _check() async {
    if (!mounted || _went) return;
    if (!await Blocker.checkPermission('accessibility')) return;
    if (!mounted || _went) return;
    if (WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) return;
    _went = true;
    _poll?.cancel();
    context.go('/perm/usage');
  }

  Future<void> _act() async {
    final st = _steps[_i];
    if (st.$3.isNotEmpty) await Blocker.openPermission(st.$3);
    if (mounted && _i < _steps.length - 1) setState(() => _i++);
  }

  @override
  Widget build(BuildContext context) {
    final st = _steps[_i];
    return Scaffold(
      body: AppBg(plain: true, child: Padding(padding: const EdgeInsets.fromLTRB(22, 8, 22, 24), child: Column(children: [
        Row(children: [
          IconButton(onPressed: () => context.pop(), icon: const Icon(Icons.arrow_back)),
          Expanded(child: Text('Step ${_i + 1} of ${_steps.length}', style: const TextStyle(color: C.muted))),
          const VoiceToggle(),
        ]),
        const SizedBox(height: 8),
        ClipRRect(borderRadius: BorderRadius.circular(4), child: LinearProgressIndicator(value: (_i + 1) / _steps.length, minHeight: 8, backgroundColor: const Color(0xFF2A2B2C), color: const Color(0xFF7ED957))),
        const Spacer(flex: 2),
        Row(children: [const MascotAvatar(size: 64), const SizedBox(width: 10), Expanded(child: Bubble([[st.$1, false]], key: ValueKey('rg$_i'), fs: 17))]),
        const Spacer(flex: 3),
        BigButton(st.$2, _act, kind: 1),
        const SizedBox(height: 8),
        if (_i < 2) TextButton(onPressed: () => setState(() => _i = 2), child: const Text('I already saw the message', style: TextStyle(color: C.muted))),
        if (_i > 0) TextButton(onPressed: () => setState(() => _i--), child: const Text('Back', style: TextStyle(color: C.muted))),
      ]))),
    );
  }
}

// 12 Popup guide (Display pop-ups while in background)
class PopupGuideScreen extends StatelessWidget {
  const PopupGuideScreen({super.key});
  @override
  Widget build(BuildContext context) {
    const steps = ['Scroll down and tap on "Apps"', 'Tap on "Special Apps"', 'Tap on "Display pop up while in background"', 'Scroll down and tap on "Study Shield"', 'Turn on the "Display pop-ups" toggle'];
    return Scaffold(
      backgroundColor: const Color(0xFF0B0B0C),
      body: SafeArea(child: Column(children: [
        Container(color: const Color(0xFF050505), padding: const EdgeInsets.fromLTRB(8, 8, 20, 18), child: Column(children: [
          Row(children: [IconButton(onPressed: () => context.pop(), icon: const Icon(Icons.arrow_back)), const Expanded(child: Text('Display pop-ups while in background', style: TextStyle(fontSize: 17)))]),
          Container(width: 110, height: 110, margin: const EdgeInsets.only(top: 8), padding: const EdgeInsets.all(14), decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xFF0D2412), border: Border.all(color: const Color(0xFF234D22), width: 3)), child: const Mascot()),
          const SizedBox(height: 8),
          const Text('Study Shield', style: TextStyle(fontSize: 21, fontWeight: FontWeight.w600)),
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

// ---------- Gift flow ----------
// 1) small gift wobbles ("Tap to open")  2) box shakes, lid pops open  3) the Rs.1 offer card rises out  4) the PRO offer screen (/pro)
double _gi(double t, double a, double b) => ((t - a) / (b - a)).clamp(0.0, 1.0).toDouble();
double _lerp(double a, double b, double t) => a + (b - a) * t;

class GiftScreen extends ConsumerStatefulWidget {
  const GiftScreen({super.key});
  @override
  ConsumerState<GiftScreen> createState() => _Gf();
}

class _Gf extends ConsumerState<GiftScreen> with TickerProviderStateMixin {
  late final AnimationController _wob = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200))..repeat(reverse: true);
  late final AnimationController _open = AnimationController(vsync: this, duration: const Duration(milliseconds: 3400));
  bool _busy = false, _opened = false;

  @override
  void initState() {
    super.initState();
    ref.read(repoProvider).giftStatus().then((g) {
      if (g['claimed'] == true && mounted && !_busy) context.go('/pro?from=gift');
    }).catchError((_) {});
  }

  @override
  void dispose() {
    _wob.dispose();
    _open.dispose();
    super.dispose();
  }

  Future<void> _tap() async {
    if (_busy) return;
    _busy = true;
    // the claim is saved on the server while the box opens; an error is handled when the animation ends
    final claim = ref.read(repoProvider).claimGift().then<Object?>((_) => null, onError: (Object e) => e);
    _wob.stop();
    setState(() => _opened = true);
    HapticFeedback.mediumImpact();
    await _open.forward();
    final err = await claim;
    if (!mounted) return;
    if (err != null) {
      toast(context, err.toString());
      _open.reset();
      setState(() {
        _opened = false;
        _busy = false;
      });
      _wob.repeat(reverse: true);
      return;
    }
    await Future.delayed(const Duration(milliseconds: 900));
    if (mounted) context.go('/pro?from=gift');
  }

  /// The gift picture is cut in two: lid = top 41%, body = bottom 59%.
  Widget _part(double gw, double gh, bool lid) => SizedBox(
        width: gw, height: gh * (lid ? .41 : .59),
        child: ClipRect(child: OverflowBox(
          alignment: lid ? Alignment.topCenter : Alignment.bottomCenter, minWidth: gw, maxWidth: gw, minHeight: gh, maxHeight: gh,
          child: Image.asset('assets/images/gift_box.png', width: gw, height: gh, fit: BoxFit.fill, semanticLabel: 'Gift box'),
        )),
      );

  Widget _offerCard() => Container(
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFFFE35A), Color(0xFFFFB800)]), boxShadow: const [BoxShadow(color: Color(0x73FFD400), blurRadius: 26, offset: Offset(0, 8))]),
        child: const FittedBox(fit: BoxFit.scaleDown, child: Padding(padding: EdgeInsets.all(6), child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('STUDY SHIELD PRO', style: TextStyle(color: Color(0xFF2B2200), fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: .5)),
          Text('₹1', style: TextStyle(color: Color(0xFF2B2200), fontSize: 32, height: 1.1, fontWeight: FontWeight.w800)),
          Text('FOR 1 MONTH', style: TextStyle(color: Color(0xFF2B2200), fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: .5)),
        ]))),
      );

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.of(context).size.width;
    final gw = (w * .46).clamp(120.0, 200.0).toDouble(); // smaller than before
    final gh = gw * 844 / 778;
    final bw = gw * 1.6, bh = gh * 2.0;
    return Scaffold(
      body: AppBg(child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _opened ? null : _tap,
        child: AnimatedBuilder(
          animation: Listenable.merge([_wob, _open]),
          builder: (_, __) {
            final t = _open.value;
            final angle = !_opened ? (_wob.value - .5) * .17 : (t < .32 ? math.sin(t / .32 * math.pi * 7) * .15 : 0.0);
            final scale = !_opened ? 1 + _wob.value * .05 : 1.0;
            final lid = Curves.easeOutBack.transform(_gi(t, .30, .52));
            final lidFade = (1 - _gi(t, .62, .82)).clamp(0.0, 1.0).toDouble();
            final card = Curves.easeOutCubic.transform(_gi(t, .46, .82));
            final spark = _gi(t, .34, .5);
            final bodyH = gh * .59, cardW = gw * .97, cardH = gw * .6;
            final cardBottom = _lerp(bodyH - cardH - 6, bodyH + gh * .22, card);
            final left = (bw - gw) / 2;
            final label = !_opened ? 'Tap to open' : (t < .5 ? 'Something is inside...' : 'You unlocked an offer!');
            Widget star(double l, double tp, double sz) => Positioned(left: l, top: tp, child: Opacity(opacity: spark, child: Text('✦', style: TextStyle(color: C.gold, fontSize: sz))));
            return Stack(children: [
              Align(alignment: Alignment.topCenter, child: Padding(padding: const EdgeInsets.only(top: 34), child: Text(_opened && t >= .5 ? 'Your gift' : 'A gift for you', style: const TextStyle(fontSize: 14, color: C.muted)))),
              Align(alignment: const Alignment(0, -.2), child: Transform.scale(scale: scale, child: Transform.rotate(angle: angle, alignment: Alignment.bottomCenter, child: SizedBox(width: bw, height: bh, child: Stack(clipBehavior: Clip.none, children: [
                star(bw * .06, bh * .26, 15), star(bw * .86, bh * .2, 15), star(bw * .78, bh * .34, 11), star(bw * .16, bh * .38, 11),
                Positioned(bottom: cardBottom, left: (bw - cardW) / 2, width: cardW, height: cardH, child: Opacity(opacity: _gi(t, .44, .52), child: _offerCard())),
                Positioned(bottom: 0, left: left, child: _part(gw, gh, false)),
                Positioned(bottom: bodyH, left: left, child: Opacity(opacity: lidFade, child: Transform.translate(offset: Offset(gw * .274 * lid, -gh * .43 * lid), child: Transform.rotate(angle: 24 * math.pi / 180 * lid, alignment: Alignment.bottomLeft, child: _part(gw, gh, true))))),
              ]))))),
              Align(alignment: const Alignment(0, .74), child: AnimatedSwitcher(duration: const Duration(milliseconds: 300), child: Text(label, key: ValueKey(label), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)))),
            ]);
          },
        ),
      )),
    );
  }
}