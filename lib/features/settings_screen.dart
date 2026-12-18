import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'dart:async';
import '../core/config/app_config.dart';
import '../core/duration_picker.dart';
import '../core/providers.dart';
import '../core/theme/app_theme.dart';
import '../core/ui.dart';
import '../core/widgets.dart';
import '../services/blocker_service.dart';
import '../services/music_service.dart';
import '../services/timer_service.dart';

const _shorts = [
  ('YouTube Shorts', 'com.google.android.youtube', 'youtube'),
  ('IG Reels', 'com.instagram.android', 'instagram'),
  ('Snapchat Spotlight', 'com.snapchat.android', 'snapchat'),
  ('Facebook Reels', 'com.facebook.katana', 'facebook'),
];
const _distracting = {'com.google.android.youtube', 'com.instagram.android', 'in.mohalla.video', 'com.facebook.katana', 'com.snapchat.android', 'com.reddit.frontpage', 'com.twitter.android', 'com.zhiliaoapp.musically'};

String _mins(int m) => m >= 60 ? '${m ~/ 60} hour${m ~/ 60 > 1 ? 's' : ''}${m % 60 > 0 ? ' ${m % 60} mins' : ''}' : '$m mins';

// Settings: profile, Blocks (limits, Shorts, websites, apps), Strict mode protections, Schedule, toggles
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});
  @override
  ConsumerState<SettingsScreen> createState() => _St();
}

class _St extends ConsumerState<SettingsScreen> {
  Map<String, dynamic>? _s;
  String _status = ''; // small "Saving... / Saved" text (auto-save)
  Timer? _statusT;
  Future<void> _queue = Future.value(); // saves run one after another, in order

  Future<void> _toggle(String k, bool v) async {
    if (k == 'strictLock') {
      // Strict mode only works while a timer is running (and it turns itself off when the timer ends).
      if (!v) return toast(context, 'Strict mode stays on until the timer ends.');
      // Strict mode is PRO only: free users go to the Upgrade screen
      if (!await userIsPro(ref)) {
        if (mounted) context.push('/pro');
        return;
      }
      final err = await ref.read(timerProvider.notifier).enableStrict();
      if (!mounted || err == null) return;
      if (err == kProRequired) {
        context.push('/pro');
      } else {
        toast(context, err);
      }
      return;
    }
    if (v && k == 'blockNotifications' && !await Blocker.checkPermission('notificationListener')) {
      toast(context, 'Allow Notification Access, then come back');
      await Blocker.openPermission('notificationListener');
    }
    final old = _s![k];
    setState(() => _s![k] = v);
    _autoSave({k: v}, {k: old});
  }

  /// Auto-save: every change goes to the database right away (only the changed switch is sent).
  /// If the server refuses (for example Strict Lock is active), the switch goes back and the reason is shown.
  void _autoSave(Map<String, dynamic> patch, Map<String, dynamic> revert) {
    final c = ProviderScope.containerOf(context, listen: false); // still valid if the user leaves the page
    _statusT?.cancel();
    if (mounted) setState(() => _status = 'Saving...');
    _queue = _queue.then((_) async {
      try {
        final saved = await c.read(repoProvider).saveSettings(patch);
        c.invalidate(settingsProvider);
        await syncNativeWith(saved, await c.read(blocklistProvider.future));
        if (patch.containsKey('sound')) c.read(timerProvider.notifier).applySound(saved['sound'] != false); // Sound OFF stops the music now, ON plays the chosen one
        if (!mounted) return;
        setState(() => _status = 'Saved ✓');
        _statusT = Timer(const Duration(milliseconds: 1500), () {
          if (mounted) setState(() => _status = '');
        });
      } catch (e) {
        if (!mounted) return;
        setState(() {
          _s!.addAll(revert);
          _status = '';
        });
        toast(context, e.toString());
      }
    });
  }

  Timer? _previewT;

  @override
  void dispose() {
    _previewT?.cancel();
    _statusT?.cancel();
    if (!ref.read(timerProvider).running) MusicService.stop();
    super.dispose();
  }

  /// Sound picker: tap = choose + hear 5 seconds (or switch right away while a session is running).
  void _pickSound(String id) {
    final n = ref.read(timerProvider.notifier);
    n.setMusic(id);
    if (!ref.read(timerProvider).running) {
      MusicService.play(id);
      _previewT?.cancel();
      _previewT = Timer(const Duration(seconds: 5), MusicService.stop);
    }
    setState(() {});
  }

  Widget _soundPicker() {
    final cur = ref.watch(timerProvider).music ?? (ref.read(prefsProvider).getString('music') ?? 'rain');
    return _card(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Study sound', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
      const SizedBox(height: 4),
      const Text('Plays while your timer runs. Tap one to choose and hear it.', style: TextStyle(fontSize: 13, color: C.muted)),
      const SizedBox(height: 10),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final m in kMusic)
          ChoiceChip(
            label: Text(m['name']!), selected: cur == m['id'], onSelected: (_) => _pickSound(m['id']!),
            selectedColor: C.green.withOpacity(.25), labelStyle: TextStyle(color: cur == m['id'] ? C.green : Colors.white, fontWeight: FontWeight.w600),
            avatar: Icon(cur == m['id'] ? Icons.volume_up : Icons.music_note, size: 16, color: cur == m['id'] ? C.green : C.muted),
          ),
      ]),
    ]));
  }

  Future<void> _setLimit(String pkg, String name, int cur) async {
    double v = cur > 0 ? cur.toDouble() : 30;
    final res = await showDialog<int>(context: context, builder: (d) => StatefulBuilder(builder: (c, set) => AlertDialog(
      title: Text('Daily limit: $name'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [Text(_mins(v.round()), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)), Slider(value: v, min: 5, max: 240, divisions: 47, activeColor: C.green, onChanged: (x) => set(() => v = x))]),
      actions: [TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancel')), TextButton(onPressed: () => Navigator.pop(d, v.round()), child: const Text('Save'))],
    )));
    if (res == null || !mounted) return;
    await guard(context, () => ref.read(blocklistProvider.notifier).mutate((b) {
          final l = b['apps'] as List;
          final i = l.indexWhere((a) => a['packageName'] == pkg);
          if (i >= 0) {
            l[i]['limitMinutes'] = res;
          } else {
            l.add({'packageName': pkg, 'name': name, 'limitMinutes': res, 'limitOnly': true});
          }
        }));
  }

  void _addApp() async {
    final usage = await Blocker.getUsageToday();
    if (!mounted) return;
    String q = '';
    showModalBottomSheet(
      context: context, isScrollControlled: true, backgroundColor: const Color(0xFF161716),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (c) => StatefulBuilder(builder: (c, set) => SizedBox(height: MediaQuery.of(c).size.height * .85, child: Consumer(builder: (c, ref, _) {
        final all = ref.watch(installedAppsProvider).valueOrNull ?? [];
        final list = all.where((a) => a.name.toLowerCase().contains(q)).toList()..sort((a, b) => (usage[b.pkg] ?? 0).compareTo(usage[a.pkg] ?? 0));
        final dis = list.where((a) => _distracting.contains(a.pkg)).toList(), rest = list.where((a) => !_distracting.contains(a.pkg)).toList();
        Widget row(AppInfo a) => ListTile(
              leading: appIconW(a), title: Text(a.name, style: const TextStyle(fontWeight: FontWeight.w600)), subtitle: (usage[a.pkg] ?? 0) > 0 ? Text(_mins(usage[a.pkg]!), style: const TextStyle(color: C.muted)) : null,
              trailing: Container(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8), decoration: BoxDecoration(color: const Color(0xFF2B2C2B), borderRadius: BorderRadius.circular(18)), child: const Row(mainAxisSize: MainAxisSize.min, children: [Icon(Icons.add, size: 18), SizedBox(width: 4), Text('Add')])),
              onTap: () { Navigator.pop(c); _setLimit(a.pkg, a.name, 0); },
            );
        return Column(children: [
          Padding(padding: const EdgeInsets.fromLTRB(20, 18, 12, 8), child: Row(children: [const Expanded(child: Text('Select an app to add limit', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700))), IconButton(onPressed: () => Navigator.pop(c), icon: const Icon(Icons.close))])),
          Padding(padding: const EdgeInsets.all(16), child: TextField(onChanged: (v) => set(() => q = v.toLowerCase()), decoration: const InputDecoration(hintText: 'Search apps', prefixIcon: Icon(Icons.search)))),
          Expanded(child: ListView(children: [
            if (dis.isNotEmpty) const Padding(padding: EdgeInsets.fromLTRB(20, 4, 20, 4), child: Text('Distracting', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700))),
            for (final a in dis) row(a),
            if (rest.isNotEmpty) const Padding(padding: EdgeInsets.fromLTRB(20, 12, 20, 4), child: Text('All apps', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700))),
            for (final a in rest) row(a),
          ])),
        ]);
      }))),
    );
  }

  Widget appIconW(AppInfo a) => a.icon == null ? const CircleAvatar(child: Icon(Icons.android)) : ClipRRect(borderRadius: BorderRadius.circular(10), child: Image.memory(a.icon!, width: 40, height: 40, gaplessPlayback: true));

  Widget _title(String t, {Widget? trailing}) => Padding(padding: const EdgeInsets.fromLTRB(2, 18, 2, 10), child: Row(children: [Expanded(child: Text(t, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700))), if (trailing != null) trailing]));

  Widget _card({required Widget child, VoidCallback? onTap, Color? color, Color? border}) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(color: color ?? C.card, borderRadius: BorderRadius.circular(18), border: border == null ? null : Border.all(color: border)),
        child: InkWell(borderRadius: BorderRadius.circular(18), onTap: onTap, child: Padding(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12), child: child)),
      );

  Widget _addPill(bool on, VoidCallback f) => InkWell(borderRadius: BorderRadius.circular(18), onTap: f, child: Container(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9), decoration: BoxDecoration(color: on ? const Color(0xFF1F3D1F) : const Color(0xFF2B2C2B), borderRadius: BorderRadius.circular(18)), child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(on ? Icons.check : Icons.add, size: 18, color: on ? C.green : Colors.white), const SizedBox(width: 4), Text(on ? 'Added' : 'Add', style: TextStyle(color: on ? C.green : Colors.white))])));

  Widget _switchCard(String k, String t, String sub, {bool gold = false, bool danger = false, bool lockedRow = false}) => _card(
        color: danger ? const Color(0xFF2A1111) : null, border: danger ? Colors.redAccent.withOpacity(.5) : null,
        child: Row(children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(t, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: danger ? const Color(0xFFFF6B6B) : Colors.white)), const SizedBox(height: 2), Text(sub, style: const TextStyle(fontSize: 13, color: C.muted))])),
          Switch(value: k == 'strictLock' ? ref.watch(timerProvider).strict : _s![k] == true, activeColor: gold ? C.gold : C.ok, onChanged: (lockedRow && k != 'strictLock') ? null : (v) => _toggle(k, v)),
        ]),
      );

  /// Log out. Asks if the user wants to continue with another Gmail / create a new account.
  Future<void> _logout() async {
    final choice = await showDialog<String>(context: context, builder: (d) => AlertDialog(
      backgroundColor: const Color(0xFF1A1B1A),
      title: const Text('Log out'),
      content: const Text('Do you want to sign in with another Gmail, or create a new account?'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancel')),
        TextButton(onPressed: () => Navigator.pop(d, 'out'), child: const Text('Just log out', style: TextStyle(color: C.muted))),
        TextButton(onPressed: () => Navigator.pop(d, 'new'), child: const Text('New Gmail / account')),
      ],
    ));
    if (choice == null || !mounted) return;
    await ref.read(authProvider.notifier).logout(anotherGmail: choice == 'new');
    if (mounted) context.go('/radar');
  }

  Future<void> _pickStyle() async {
    final v = await showModalBottomSheet<String>(context: context, backgroundColor: C.sheet, builder: (c) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
      const SizedBox(height: 12),
      const Text('Timer style', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
      ListTile(leading: const Icon(Icons.timer_outlined), title: const Text('Digital timer'), trailing: ref.read(timerStyleProvider) == 'digital' ? const Icon(Icons.check, color: C.green) : null, onTap: () => Navigator.pop(c, 'digital')),
      ListTile(leading: const Icon(Icons.flip), title: const Text('Flip clock'), trailing: ref.read(timerStyleProvider) == 'flip' ? const Icon(Icons.check, color: C.green) : null, onTap: () => Navigator.pop(c, 'flip')),
      const SizedBox(height: 8),
    ])));
    if (v != null) setTimerStyle(ref, v);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(timerNoticeProvider, (p, m) {
      if (m == null) return;
      ref.read(timerNoticeProvider.notifier).state = null;
      if (m == kProRequired) {
        context.push('/pro');
      } else {
        toast(context, m);
      }
    });
    final st = ref.watch(settingsProvider);
    final bl = ref.watch(blocklistProvider).valueOrNull;
    final user = ref.watch(authProvider);
    final locked = ref.watch(timerProvider).locked;
    final isPro = ref.watch(isProProvider);
    _s ??= st.valueOrNull == null ? null : Map<String, dynamic>.from(st.value!);
    final apps = ((bl?['apps'] ?? []) as List).map((a) => Map<String, dynamic>.from(a)).toList();
    final limited = apps.where((a) => ((a['limitMinutes'] ?? 0) as num) > 0).toList();
    final reels = Map<String, dynamic>.from(((bl?['extra'] ?? {}) as Map)['reels'] ?? {});
    return Scaffold(
      body: Stack(children: [
        AppBg(child: _s == null ? AsyncView(value: st, onRetry: () => ref.invalidate(settingsProvider), builder: (_) => const SizedBox()) : ListView(padding: EdgeInsets.fromLTRB(20, 10, 20, 130 + MediaQuery.of(context).padding.bottom), children: [
          Row(children: [const MascotAvatar(size: 44), const SizedBox(width: 10), const Text('Study Shield', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700)), const Spacer(), const Text('Settings', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800))]),
          if (_status.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Align(alignment: Alignment.centerRight, child: Text(_status, style: const TextStyle(fontSize: 12, color: C.muted)))),
          const SizedBox(height: 10),
          _card(child: Row(children: [
            const MascotAvatar(size: 64), const SizedBox(width: 14),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${user?['name'] ?? ''}', style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
              Row(children: [
                Flexible(child: Text('${user?['email'] ?? ''}'.contains('guest.studylock.app') ? 'Guest account' : '${user?['email'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.muted, fontSize: 13))),
                if (isPro) ...[const SizedBox(width: 8), const ProDiamond(size: 18)], // golden glowing diamond = PRO is active
              ]),
              const SizedBox(height: 6),
              InkWell(borderRadius: BorderRadius.circular(12), onTap: () async {
                final c = TextEditingController(text: '${user?['name'] ?? ''}');
                final v = await showDialog<String>(context: context, builder: (d) => AlertDialog(title: const Text('Edit Profile'), content: TextField(controller: c, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(hintText: 'Name')), actions: [TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancel')), TextButton(onPressed: () => Navigator.pop(d, c.text.trim()), child: const Text('Save'))]));
                if (v != null && v.isNotEmpty && context.mounted) await guard(context, () => ref.read(authProvider.notifier).updateProfile(v, '${user?['photo'] ?? ''}'));
              }, child: Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3), decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: C.green.withOpacity(.5))), child: const Text('Edit Profile', style: TextStyle(color: C.green, fontSize: 12, fontWeight: FontWeight.w600)))),
            ])),
          ])),

          if (!isPro) Container(margin: const EdgeInsets.only(bottom: 4), padding: const EdgeInsets.all(18), decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(22)), child: Row(children: [
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [const Text('Study Shield', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)), const SizedBox(width: 8), Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2), decoration: BoxDecoration(color: C.gold, borderRadius: BorderRadius.circular(12)), child: const Text('PRO', style: TextStyle(color: Color(0xFF2B2200), fontWeight: FontWeight.w800)))]),
              const SizedBox(height: 8),
              const Text('Unlock 2x focus with strict mode and more features.', style: TextStyle(fontSize: 15, height: 1.3)),
              const SizedBox(height: 10),
              InkWell(onTap: () => context.push('/pro'), child: const Text('Upgrade to Pro', style: TextStyle(color: C.green, fontSize: 16, fontWeight: FontWeight.w600, decoration: TextDecoration.underline))),
            ])),
            const Mascot(size: 84),
          ])),

          _title('App Limits', trailing: InkWell(onTap: _addApp, child: const Row(children: [Icon(Icons.add, color: C.green, size: 20), SizedBox(width: 4), Text('Add App', style: TextStyle(color: C.green, fontSize: 16))]))),
          if (limited.isEmpty) _card(child: const Text('No app limits yet. Tap "Add App" to set a daily limit.', style: TextStyle(color: C.muted))),
          for (final a in limited) _card(onTap: () => _setLimit(a['packageName'], '${a['name'] ?? a['packageName']}', (a['limitMinutes'] as num).toInt()), child: Row(children: [
            BrandIcon(a['packageName'], size: 44), const SizedBox(width: 14),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('${a['name'] ?? a['packageName']}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)), Text('${_mins((a['limitMinutes'] as num).toInt())} Limit', style: const TextStyle(color: C.muted))])),
            IconButton(tooltip: 'Remove limit', icon: const Icon(Icons.delete_outline, color: Colors.redAccent), onPressed: () => guard(context, () => ref.read(blocklistProvider.notifier).mutate((b) {
                  final l = b['apps'] as List;
                  final i = l.indexWhere((x) => x['packageName'] == a['packageName']);
                  if (i < 0) return;
                  l[i]['limitOnly'] == true ? l.removeAt(i) : l[i]['limitMinutes'] = 0;
                }))),
          ])),

          _title('Block Shorts'),
          for (final r in _shorts) _card(child: Row(children: [
            BrandIcon(r.$2, size: 44), const SizedBox(width: 14), Expanded(child: Text(r.$1, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600))),
            _addPill(reels[r.$3] == true, () => guard(context, () => ref.read(blocklistProvider.notifier).mutate((b) => ((b['extra'] as Map)['reels'] as Map)[r.$3] = reels[r.$3] != true))),
          ])),

          _title('Other blocks'),
          _card(onTap: () => context.push('/websites'), child: Row(children: [const Icon(Icons.public, size: 40, color: C.muted), const SizedBox(width: 14), const Expanded(child: Text('Block Websites', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600))), _addPill(((bl?['extra'] ?? {}) as Map)['websites'] is List && (((bl?['extra'] as Map)['websites']) as List).isNotEmpty, () => context.push('/websites'))])),
          _card(onTap: () => context.push('/apps'), child: Row(children: [const Icon(Icons.apps, size: 40, color: C.muted), const SizedBox(width: 14), Expanded(child: Text('Select Apps to Block  (${apps.where((a) => a['limitOnly'] != true).length})', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600))), const Icon(Icons.chevron_right)])),

          _title('Strict mode protections'),
          _card(child: const Row(children: [Icon(Icons.lock_clock, color: Color(0xFFFF6B6B)), SizedBox(width: 12), Expanded(child: Text('While a timer is running with Strict mode ON, uninstalling Study Shield, force stop, clear data and turning off its Accessibility are blocked. Other apps and Settings work normally. When the timer ends, everything unlocks by itself.', style: TextStyle(color: C.muted, fontSize: 13.5, height: 1.3)))])),
          _switchCard('blockSplitScreen', 'Block split screen', 'Cannot use blocked apps in split screen'),
          _switchCard('blockFloatingWindow', 'Block floating window', 'Cannot use blocked apps in floating window'),

          _title('Study'),
          _card(onTap: () => context.push('/schedule'), child: Row(children: [const Icon(Icons.calendar_month, size: 34, color: C.muted), const SizedBox(width: 14), const Expanded(child: Text('Schedule', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600))), const Icon(Icons.chevron_right)])),
          _switchCard('strictLock', 'Strict mode', 'Start the timer first. Then turn this on to block uninstalling Study Shield until the timer ends.', gold: true, lockedRow: locked),
          _card(onTap: _pickStyle, child: Row(children: [const Icon(Icons.timer_outlined, size: 34, color: C.muted), const SizedBox(width: 14), Expanded(child: Text('Timer style: ${ref.watch(timerStyleProvider) == 'flip' ? 'Flip clock' : 'Digital timer'}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600))), const Icon(Icons.chevron_right, color: C.muted)])),
          _switchCard('blockApps', 'Block Apps', 'Select apps to block during study'),
          _switchCard('blockNotifications', 'Block Notifications', 'Silence notifications while studying'),
          _switchCard('internetProtection', 'Internet Protection', 'Block unsafe websites & content'),
          _switchCard('sound', 'Sound', 'Focus music while studying'),
          if (_s!['sound'] != false) _soundPicker(),
          const SizedBox(height: 6),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            TextButton(onPressed: locked ? null : _logout, child: const Text('Log out', style: TextStyle(color: C.muted))),
            TextButton(onPressed: locked ? null : () async {
              final ok = await showDialog<bool>(context: context, builder: (d) => AlertDialog(title: const Text('Delete account'), content: const Text('This permanently deletes your account and all data.'), actions: [TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')), TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('Delete', style: TextStyle(color: Colors.redAccent)))])) ?? false;
              if (ok && context.mounted) await guard(context, () async { await ref.read(authProvider.notifier).deleteAccount(); if (context.mounted) context.go('/radar'); });
            }, child: const Text('Delete account', style: TextStyle(color: Colors.redAccent))),
          ]),
        ])),
        const NavBar(2),
      ]),
    );
  }
}
