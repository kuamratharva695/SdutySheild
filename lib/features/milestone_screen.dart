import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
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

  @override
  Widget build(BuildContext context) {
    final name = ref.watch(authProvider)?['name'] ?? '';
    final mins = ref.watch(completedProvider)?['minutes'] ?? 0;
    final score = ref.watch(achievementsProvider).valueOrNull?['focusScore'];
    void done(String to) {
      ref.read(completedProvider.notifier).state = null;
      context.go(to);
    }

    final msg = 'I focused for $mins minutes on Study Shield!${score != null ? ' Focus Score $score%' : ''}';
    return Scaffold(
      body: AppBg(child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(30, 20, 30, 20), child: Column(children: [
        Container(width: 110, height: 110, decoration: BoxDecoration(color: C.green, shape: BoxShape.circle, boxShadow: [BoxShadow(color: C.green.withOpacity(.7), blurRadius: 40)]), child: const Icon(Icons.check, size: 64, color: Colors.white)),
        const SizedBox(height: 12),
        const Text('Great Job!', style: TextStyle(fontSize: 42, fontWeight: FontWeight.w800)),
        const Text('You completed your study session.', textAlign: TextAlign.center, style: TextStyle(fontSize: 16)),
        const SizedBox(height: 22),
        RepaintBoundary(key: _key, child: Container(width: 250, padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: const Color(0xFFF7FFF2), borderRadius: BorderRadius.circular(26)), child: Column(children: [
          const Mascot(size: 120),
          Text(name, textAlign: TextAlign.center, style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w800, color: Color(0xFF0E5A1A))),
          const SizedBox(height: 6),
          Text('I Focused for $mins Minutes', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Color(0xFF0B3D12))),
          Text('Time Studied $mins min', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF0B3D12))),
          Text.rich(TextSpan(style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Color(0xFF0B3D12)), children: [const TextSpan(text: 'Focus Score '), TextSpan(text: score == null ? '—' : '$score%', style: const TextStyle(color: Color(0xFF2FB53A)))])),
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
