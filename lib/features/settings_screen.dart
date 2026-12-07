import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../core/providers.dart';
import '../core/theme/app_theme.dart';
import '../core/ui.dart';
import '../core/widgets.dart';
import '../services/blocker_service.dart';
import '../services/timer_service.dart';

// 19 Settings
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});
  @override
  ConsumerState<SettingsScreen> createState() => _St();
}

class _St extends ConsumerState<SettingsScreen> {
  Map<String, dynamic>? _s;
  bool _busy = false;

  static const _rows = [
    ('strictLock', Icons.lock, 'Strict Lock', 'Block all distracting apps forcefully', Color(0xFFC99A14), null),
    ('blockApps', Icons.apps, 'Block Apps', 'Select apps to block during study', Color(0xFF3B3FB0), '/apps'),
    ('blockNotifications', Icons.notifications, 'Block Notifications', 'Silence notifications while studying', Color(0xFF8B2A1A), null),
    ('studySchedule', Icons.schedule, 'Study Schedule', 'Set timed study sessions', Color(0xFF1F2F6A), '/schedule'),
    ('youtubeStudyMode', Icons.play_arrow, 'YouTube Study Mode', 'Only allow educational videos', Color(0xFF7A1C1C), null),
    ('internetProtection', Icons.shield, 'Internet Protection', 'Block unsafe websites & content', Color(0xFF2A4D8F), '/websites'),
    ('uninstallProtection', Icons.lock, 'Uninstall Protection', 'Prevent app from being uninstalled', Color(0xFFA32A2A), null),
    ('sound', Icons.volume_up, 'Sound', 'Focus music while studying', Color(0xFF2A6B3A), null),
  ];

  Future<void> _toggle(String k, bool v) async {
    if (v && k == 'blockNotifications' && !await Blocker.checkPermission('notificationListener')) {
      toast(context, 'Allow Notification Access, then come back');
      await Blocker.openPermission('notificationListener');
    }
    if (v && k == 'uninstallProtection' && !await Blocker.checkPermission('deviceAdmin')) {
      toast(context, 'Activate Device Admin to protect from uninstall');
      await Blocker.openPermission('deviceAdmin');
    }
    setState(() => _s![k] = v);
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    try {
      final saved = await ref.read(repoProvider).saveSettings(_s!);
      ref.invalidate(settingsProvider);
      final bl = await ref.read(blocklistProvider.future);
      await syncNativeWith(saved, bl);
      if (mounted) toast(context, 'Settings saved');
    } catch (e) {
      if (mounted) toast(context, e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final st = ref.watch(settingsProvider);
    final user = ref.watch(authProvider);
    final locked = ref.watch(timerProvider).locked;
    _s ??= st.valueOrNull == null ? null : Map<String, dynamic>.from(st.value!);
    return Scaffold(
      body: Stack(children: [
        AppBg(glow: true, child: _s == null ? AsyncView(value: st, onRetry: () => ref.invalidate(settingsProvider), builder: (_) => const SizedBox()) : ListView(padding: const EdgeInsets.fromLTRB(30, 10, 30, 130), children: [
          Row(children: [const MascotAvatar(size: 44), const SizedBox(width: 10), const Text('Study Lock', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700)), const Spacer(), const Text('Settings', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800))]),
          const SizedBox(height: 14),
          Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: const Color(0xCC141C16), borderRadius: BorderRadius.circular(18), border: Border.all(color: C.green.withOpacity(.25))), child: Row(children: [
            const MascotAvatar(size: 68), const SizedBox(width: 14),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${user?['name'] ?? ''}', style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
              Text('${user?['email'] ?? ''}', style: const TextStyle(color: C.green, fontSize: 12)),
              const SizedBox(height: 6),
              InkWell(borderRadius: BorderRadius.circular(12), onTap: () async {
                final c = TextEditingController(text: '${user?['name'] ?? ''}');
                final v = await showDialog<String>(context: context, builder: (d) => AlertDialog(title: const Text('Edit Profile'), content: TextField(controller: c, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(hintText: 'Name')), actions: [TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancel')), TextButton(onPressed: () => Navigator.pop(d, c.text.trim()), child: const Text('Save'))]));
                if (v != null && v.isNotEmpty && context.mounted) await guard(context, () => ref.read(authProvider.notifier).updateProfile(v, '${user?['photo'] ?? ''}'));
              }, child: Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3), decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: C.green.withOpacity(.5))), child: const Text('Edit Profile', style: TextStyle(color: C.green, fontSize: 12, fontWeight: FontWeight.w600)))),
            ])),
          ])),
          const SizedBox(height: 12),
          for (final r in _rows)
            Builder(builder: (_) {
              final danger = r.$1 == 'uninstallProtection', gold = r.$1 == 'strictLock';
              final on = _s![r.$1] == true;
              final lockedRow = locked && (gold || danger);
              return Container(
                margin: const EdgeInsets.only(bottom: 7), height: 54,
                decoration: BoxDecoration(color: danger ? const Color(0xFF2A1111) : const Color(0xCC141C16), borderRadius: BorderRadius.circular(16), border: Border.all(color: danger ? Colors.redAccent.withOpacity(.6) : C.green.withOpacity(.2))),
                child: InkWell(borderRadius: BorderRadius.circular(16), onTap: r.$6 == null ? null : () => context.push(r.$6!), child: Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: Row(children: [
                  CircleAvatar(radius: 17, backgroundColor: r.$5, child: Icon(r.$2, size: 18, color: Colors.white)),
                  const SizedBox(width: 12),
                  Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [Text(r.$3, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: danger ? const Color(0xFFFF6B6B) : Colors.white)), Text(r.$4, style: const TextStyle(fontSize: 11.5, color: C.muted))])),
                  if (danger) const Padding(padding: EdgeInsets.only(right: 6), child: Text('DANGER', style: TextStyle(color: Color(0xFFFF6B6B), fontSize: 10, fontWeight: FontWeight.w800))),
                  Switch(value: on, activeColor: gold ? C.gold : C.ok, activeTrackColor: gold ? C.gold.withOpacity(.5) : null, onChanged: lockedRow ? null : (v) => _toggle(r.$1, v)),
                ]))),
              );
            }),
          const SizedBox(height: 4),
          BigButton(_busy ? 'Saving...' : 'Save Settings', _busy ? null : _save),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            TextButton(onPressed: locked ? null : () async { await ref.read(authProvider.notifier).logout(); if (context.mounted) context.go('/login'); }, child: const Text('Log out', style: TextStyle(color: C.muted))),
            TextButton(onPressed: locked ? null : () async {
              final ok = await showDialog<bool>(context: context, builder: (d) => AlertDialog(title: const Text('Delete account'), content: const Text('This permanently deletes your account and all data.'), actions: [TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')), TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('Delete', style: TextStyle(color: Colors.redAccent)))])) ?? false;
              if (ok && context.mounted) await guard(context, () async { await ref.read(authProvider.notifier).deleteAccount(); if (context.mounted) context.go('/login'); });
            }, child: const Text('Delete account', style: TextStyle(color: Colors.redAccent))),
          ]),
        ])),
        const Positioned(bottom: 28, left: 0, right: 0, child: Center(child: NavPill(2))),
      ]),
    );
  }
}
