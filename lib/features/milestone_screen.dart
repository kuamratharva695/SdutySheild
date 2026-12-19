import 'dart:io';
import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../core/config/app_config.dart';
import '../core/config/env.dart';
import '../core/providers.dart';
import '../core/theme/app_theme.dart';
import '../core/ui.dart';
import '../core/widgets.dart';
import '../services/blocker_service.dart';

// 13 Milestone card: only the logo (no "Study Shield" text), name = signup name
class MilestoneScreen extends ConsumerStatefulWidget {
  const MilestoneScreen({super.key});
  @override
  ConsumerState<MilestoneScreen> createState() => _Ms();
}

class _Ms extends ConsumerState<MilestoneScreen> {
  final _key = GlobalKey();
  bool _capturing = false;

  Future<File> _cardPng() async {
    setState(() => _capturing = true); // hide the Instagram button inside the picture
    await WidgetsBinding.instance.endOfFrame;
    final b = _key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: 3);
    final bytes = (await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
    if (mounted) setState(() => _capturing = false);
    final f = File('${(await getTemporaryDirectory()).path}/milestone_story.png');
    return f.writeAsBytes(bytes);
  }

  /// Opens the Instagram Story editor directly (card as sticker on a green background).
  Future<void> _story(String msg) async {
    try {
      final f = await _cardPng();
      final ok = await Blocker.shareInstagramStory(f.path, Env.facebookAppId);
      if (!ok) {
        if (mounted) toast(context, Env.facebookAppId.isEmpty ? 'Set FACEBOOK_APP_ID to open Instagram Stories directly. Opening share sheet.' : 'Instagram is not installed. Opening share sheet.');
        await Share.shareXFiles([XFile(f.path)], text: msg);
      }
    } catch (e) {
      if (mounted) toast(context, 'Could not share: $e');
    }
  }

  Future<void> _shareImage(String msg) async {
    try {
      await Share.shareXFiles([XFile((await _cardPng()).path)], text: msg);
    } catch (_) {
      await Share.share(msg);
    }
  }

  String _dur(int sec) {
    final h = sec ~/ 3600, m = (sec % 3600) ~/ 60;
    return h > 0 ? (m > 0 ? '${h}h ${m}m' : '${h}h') : '${m}m';
  }

  @override
  Widget build(BuildContext context) {
    final name = ref.watch(authProvider)?['name'] ?? '';
    final d = ref.watch(completedProvider) ?? const <String, dynamic>{};
    final todaySec = (d['todaySeconds'] as num?)?.toInt() ?? (((d['minutes'] as num?)?.toInt() ?? 0) * 60);
    final sessionSec = (d['sessionSeconds'] as num?)?.toInt() ?? 0;
    final streak = (d['streak'] as num?)?.toInt() ?? 0;
    final blocked = (d['blocked'] as num?)?.toInt() ?? 0;
    final apps = List<String>.from((d['blockedApps'] as List?) ?? const []);
    final score = ref.watch(achievementsProvider).valueOrNull?['focusScore'];
    void done(String to) {
      ref.read(completedProvider.notifier).state = null;
      context.go(to);
    }

    final msg = 'I studied ${_dur(todaySec)} today on Study Shield!${blocked > 0 ? ' I blocked $blocked distractions.' : ''}${streak > 1 ? ' $streak day streak.' : ''}${score != null ? ' Focus Score $score%.' : ''}';
    const ink = Color(0xFF0B3D12);
    return Scaffold(
      body: AppBg(child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(30, 20, 30, 20), child: Column(children: [
        Container(width: 96, height: 96, decoration: BoxDecoration(color: C.green, shape: BoxShape.circle, boxShadow: [BoxShadow(color: C.green.withValues(alpha: .7), blurRadius: 40)]), child: const Icon(Icons.check, size: 56, color: Colors.white)),
        const SizedBox(height: 10),
        const Text('Great Job!', style: TextStyle(fontSize: 38, fontWeight: FontWeight.w800)),
        Text('You studied more than an hour today.', textAlign: TextAlign.center, style: const TextStyle(fontSize: 15, color: C.muted)),
        const SizedBox(height: 18),
        RepaintBoundary(key: _key, child: Container(width: 280, padding: const EdgeInsets.fromLTRB(16, 16, 16, 14), decoration: BoxDecoration(color: const Color(0xFFF7FFF2), borderRadius: BorderRadius.circular(26)), child: Column(children: [
          const Mascot(size: 96),
          const Text(kAppName, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Color(0xFF2FB53A), letterSpacing: .6)),
          const SizedBox(height: 2),
          Text(name, textAlign: TextAlign.center, style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w800, color: Color(0xFF0E5A1A))),
          const SizedBox(height: 8),
          Text('I Focused for ${_dur(todaySec)} today', textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: ink)),
          if (sessionSec >= 60) Text('Last session ${_dur(sessionSec)}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: ink)),
          const SizedBox(height: 4),
          Text.rich(TextSpan(style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: ink), children: [const TextSpan(text: 'Focus Score '), TextSpan(text: score == null ? '—' : '$score%', style: const TextStyle(color: Color(0xFF2FB53A)))])),
          if (blocked > 0) ...[
            const SizedBox(height: 8),
            Text('Blocked $blocked distractions', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: ink)),
            if (apps.isNotEmpty) Text(apps.join(', '), textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: Color(0xFF3C6B44))),
          ],
          if (streak >= 1) ...[
            const SizedBox(height: 10),
            Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8), decoration: BoxDecoration(color: const Color(0xFFE3F7D8), borderRadius: BorderRadius.circular(14)), child: Text(streak == 1 ? '🔥 Day 1 done. Congratulations!' : '🔥 $streak days in a row. Congratulations!', textAlign: TextAlign.center, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Color(0xFF0E5A1A)))),
          ],
          if (!_capturing) ...[
            const SizedBox(height: 10),
            InkWell(borderRadius: BorderRadius.circular(17), onTap: () => _story(msg), child: Container(height: 34, width: double.infinity, alignment: Alignment.center, decoration: BoxDecoration(borderRadius: BorderRadius.circular(17), gradient: const LinearGradient(colors: [Color(0xFF8A3AB9), Color(0xFFE95950), Color(0xFFFCCC63)])), child: const Text('Share to Instagram Story', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Colors.white)))),
          ],
        ]))),
        const SizedBox(height: 18),
        BigButton('Share Milestone', () => _shareImage(msg), kind: 2),
        const SizedBox(height: 10),
        BigButton('View Progress', () => done('/achievements')),
        const SizedBox(height: 10),
        BigButton('Back to Home', () => done('/home'), kind: 2),
      ]))),
    );
  }
}
