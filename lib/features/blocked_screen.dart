import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../core/providers.dart';
import '../core/theme/app_theme.dart';
import '../core/ui.dart';
import '../core/widgets.dart';

// 15 "<App> is blocked during focus" popup (Flutter fallback; the live overlay is native)
class BlockedScreen extends ConsumerWidget {
  final String app;
  const BlockedScreen({super.key, this.app = 'YouTube'});
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        body: AppBg(plain: true, child: Padding(padding: const EdgeInsets.fromLTRB(22, 0, 22, 30), child: Column(children: [
          const Spacer(),
          const Mascot(size: 220),
          const Text('Study Lock', style: TextStyle(fontSize: 32, fontWeight: FontWeight.w700)),
          const SizedBox(height: 22),
          Stack(clipBehavior: Clip.none, children: [
            Container(width: 76, height: 76, decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle), alignment: Alignment.center, child: Text(app.isEmpty ? '?' : app[0], style: const TextStyle(color: Colors.red, fontSize: 34, fontWeight: FontWeight.w800))),
            Positioned(right: -4, bottom: -2, child: Container(width: 26, height: 26, decoration: BoxDecoration(color: const Color(0xFFFF7A1A), shape: BoxShape.circle, border: Border.all(color: const Color(0xFF0B0B0C), width: 2)), child: const Icon(Icons.block, size: 16, color: Colors.white))),
          ]),
          const SizedBox(height: 18),
          Text('$app is blocked\nduring focus', textAlign: TextAlign.center, style: const TextStyle(fontSize: 27, fontWeight: FontWeight.w700, height: 1.3)),
          const Spacer(),
          if (app == 'YouTube')
            InkWell(borderRadius: BorderRadius.circular(20), onTap: () async {
              await guard(context, () async {
                final s = Map<String, dynamic>.from(await ref.read(settingsProvider.future))..['youtubeStudyMode'] = true;
                await ref.read(repoProvider).saveSettings(s);
                ref.invalidate(settingsProvider);
                if (context.mounted) toast(context, 'YouTube Study Mode ON: Shorts are blocked');
              });
            }, child: Container(width: double.infinity, padding: const EdgeInsets.symmetric(vertical: 28), decoration: BoxDecoration(color: const Color(0xFF171818), borderRadius: BorderRadius.circular(20)), child: const Column(children: [Text('Want to study on YouTube?', style: TextStyle(fontSize: 19)), SizedBox(height: 6), Text('Block shorts & distracting channels ›', style: TextStyle(color: C.green, fontSize: 16))]))),
          const SizedBox(height: 20),
          BigButton('Stay in Focus', () => context.go('/home'), kind: 1),
        ]))),
      );
}
