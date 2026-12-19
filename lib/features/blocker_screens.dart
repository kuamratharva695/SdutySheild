import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../core/providers.dart';
import '../core/theme/app_theme.dart';
import '../core/ui.dart';
import '../core/widgets.dart';
import '../services/blocker_service.dart';

Widget appIcon(AppInfo a) => a.icon == null ? const CircleAvatar(child: Icon(Icons.android)) : ClipRRect(borderRadius: BorderRadius.circular(10), child: Image.memory(a.icon!, width: 40, height: 40, gaplessPlayback: true));

// Block Apps: popular distractions (Moj, Facebook, Reddit, Snapchat, YouTube) + every installed app
class AppsScreen extends ConsumerStatefulWidget {
  /// true right after the Rs.1 offer: the user picks the apps to block first, then goes Home.
  final bool onboarding;
  const AppsScreen({super.key, this.onboarding = false});
  @override
  ConsumerState<AppsScreen> createState() => _Ap();
}

class _Ap extends ConsumerState<AppsScreen> {
  String _q = '';

  Future<void> _toggle(String pkg, String name, bool on) => guard(context, () => ref.read(blocklistProvider.notifier).mutate((b) {
        final l = b['apps'] as List;
        if (on) {
          final i = l.indexWhere((x) => x['packageName'] == pkg);
          if (i >= 0) {
            l[i]['limitOnly'] = false;
          } else {
            l.add({'packageName': pkg, 'name': name, 'limitMinutes': 0});
          }
        } else {
          l.removeWhere((x) => x['packageName'] == pkg);
        }
      }));

  Future<void> _limit(String pkg, String name, int cur) async {
    double v = cur.toDouble();
    final res = await showDialog<int>(
      context: context,
      builder: (d) => StatefulBuilder(builder: (c, set) => AlertDialog(
        title: Text('Daily limit: $name'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [Text(v == 0 ? 'No daily limit (blocked in focus only)' : '${v.round()} min / day'), Slider(value: v, min: 0, max: 240, divisions: 48, onChanged: (x) => set(() => v = x))]),
        actions: [TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancel')), TextButton(onPressed: () => Navigator.pop(d, v.round()), child: const Text('Save'))],
      )),
    );
    if (res == null || !mounted) return;
    await guard(context, () => ref.read(blocklistProvider.notifier).mutate((b) {
          final i = (b['apps'] as List).indexWhere((a) => a['packageName'] == pkg);
          if (i >= 0) (b['apps'] as List)[i]['limitMinutes'] = res;
        }));
  }

  @override
  Widget build(BuildContext context) {
    final bl = ref.watch(blocklistProvider);
    final apps = ref.watch(installedAppsProvider);
    final cat = ref.watch(catalogProvider).valueOrNull ?? [];
    final ob = widget.onboarding;
    final picked = ((bl.valueOrNull?['apps'] as List?) ?? const []).where((a) => a['limitOnly'] != true).length;
    return Scaffold(
      appBar: AppBar(title: Text(ob ? 'Choose apps to block' : 'Block Apps'), automaticallyImplyLeading: !ob),
      bottomNavigationBar: ob ? SafeArea(child: Padding(padding: const EdgeInsets.fromLTRB(22, 8, 22, 14), child: BigButton(picked == 0 ? 'Skip for now' : 'Continue ($picked selected) →', () => context.go('/home'), kind: 1))) : null,
      body: AppBg(child: AsyncView(value: bl, onRetry: () => ref.invalidate(blocklistProvider), builder: (b) {
        final sel = {for (final a in (b['apps'] as List)) if (a['limitOnly'] != true) a['packageName'] as String: Map<String, dynamic>.from(a)};
        final catPk = cat.map((c) => c['packageName']).toSet();
        return ListView(padding: const EdgeInsets.all(16), children: [
          if (ob) const Padding(padding: EdgeInsets.only(bottom: 14), child: Row(children: [MascotAvatar(size: 56), SizedBox(width: 12), Expanded(child: Text('Pick the apps that distract you. Study Shield will block them while you focus.', style: TextStyle(fontSize: 15.5, height: 1.3)))])),
          const Text('Popular distractions', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
          const SizedBox(height: 8),
          for (final c in cat) _row(c['name'], c['packageName'], sel, null),
          const SizedBox(height: 14),
          TextField(onChanged: (v) => setState(() => _q = v.toLowerCase()), decoration: const InputDecoration(hintText: 'Search installed apps', prefixIcon: Icon(Icons.search))),
          const SizedBox(height: 8),
          AsyncView(value: apps, onRetry: () => ref.invalidate(installedAppsProvider), builder: (list) => Column(children: [
            for (final a in list.where((a) => !catPk.contains(a.pkg) && (a.name.toLowerCase().contains(_q) || a.pkg.contains(_q)))) _row(a.name, a.pkg, sel, a),
          ])),
        ]);
      })),
    );
  }

  Widget _row(String name, String pkg, Map<String, Map<String, dynamic>> sel, AppInfo? info) {
    final on = sel.containsKey(pkg);
    final lim = on ? ((sel[pkg]!['limitMinutes'] ?? 0) as num).toInt() : 0;
    return Container(
      margin: const EdgeInsets.only(bottom: 8), padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(16)),
      child: Row(children: [
        BrandIcon(pkg, size: 42),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(name, style: const TextStyle(fontWeight: FontWeight.w700)), Text(on && lim > 0 ? 'Limit: $lim min/day' : pkg, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, color: C.muted))])),
        if (on) IconButton(tooltip: 'Daily limit', icon: const Icon(Icons.timer_outlined), onPressed: () => _limit(pkg, name, lim)),
        Switch(value: on, activeThumbColor: C.green, onChanged: (v) => _toggle(pkg, name, v)),
      ]),
    );
  }
}

// Website blocker (used by Internet Protection)
class WebsitesScreen extends ConsumerStatefulWidget {
  const WebsitesScreen({super.key});
  @override
  ConsumerState<WebsitesScreen> createState() => _Wb();
}

class _Wb extends ConsumerState<WebsitesScreen> {
  final _c = TextEditingController();
  String? _clean(String s) {
    final d = s.trim().toLowerCase().replaceAll(RegExp(r'^https?://'), '').replaceAll(RegExp(r'^www\.'), '').split('/').first;
    return RegExp(r'^[a-z0-9-]+(\.[a-z0-9-]+)+$').hasMatch(d) ? d : null;
  }

  @override
  Widget build(BuildContext context) {
    final bl = ref.watch(blocklistProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Internet Protection')),
      body: AppBg(child: AsyncView(value: bl, onRetry: () => ref.invalidate(blocklistProvider), builder: (b) {
        final ex = b['extra'] as Map;
        final sites = List<String>.from(ex['websites']);
        return ListView(padding: const EdgeInsets.all(16), children: [
          Row(children: [
            Expanded(child: TextField(controller: _c, keyboardType: TextInputType.url, decoration: const InputDecoration(hintText: 'example.com'))),
            const SizedBox(width: 8),
            SizedBox(width: 84, child: FilledButton(style: FilledButton.styleFrom(backgroundColor: C.green, foregroundColor: C.ink), onPressed: () async {
              final d = _clean(_c.text);
              if (d == null) return toast(context, 'Enter a valid domain');
              if (sites.contains(d)) return toast(context, 'Already added');
              _c.clear();
              await guard(context, () => ref.read(blocklistProvider.notifier).mutate((bb) => ((bb['extra'] as Map)['websites'] as List).add(d)));
            }, child: const Text('Add'))),
          ]),
          const SizedBox(height: 12),
          SwitchListTile(contentPadding: EdgeInsets.zero, activeThumbColor: C.green, title: const Text('Block all day'), subtitle: const Text('Not only during focus'), value: ex['strictWebsite'] == true, onChanged: (v) => guard(context, () => ref.read(blocklistProvider.notifier).mutate((bb) => (bb['extra'] as Map)['strictWebsite'] = v))),
          if (sites.isEmpty) const Padding(padding: EdgeInsets.all(24), child: Center(child: Text('No websites blocked yet'))),
          for (final s in sites) ListTile(leading: const Icon(Icons.language), title: Text(s), trailing: IconButton(icon: const Icon(Icons.delete_outline, color: Colors.redAccent), onPressed: () => guard(context, () => ref.read(blocklistProvider.notifier).mutate((bb) => ((bb['extra'] as Map)['websites'] as List).remove(s))))),
        ]);
      })),
    );
  }
}
