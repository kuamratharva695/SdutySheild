import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import '../core/providers.dart';
import '../core/theme/app_theme.dart';
import '../core/ui.dart';
import '../core/widgets.dart';

String _dur(int sec) {
  final h = sec ~/ 3600, m = (sec % 3600) ~/ 60;
  return h > 0 ? (m > 0 ? '${h}h ${m}m' : '${h}h') : '${m}m';
}

String _hours(int sec) => sec >= 3600 ? '${(sec / 3600).toStringAsFixed(sec >= 36000 ? 0 : 1)} Hours' : '${sec ~/ 60} Min';

// 17 Achievements
/// "Your journey": every number is real (from your timers).
Widget _journey(Map<String, dynamic> d, WidgetRef ref) {
  final goalH = int.tryParse(('${ref.watch(onboardingProvider).valueOrNull?['studyGoal'] ?? ''}').split(' ').first) ?? 0;
  final today = (d['todaySeconds'] as num?)?.toInt() ?? 0, week = (d['weekSeconds'] as num?)?.toInt() ?? 0;
  final first = d['firstSessionAt'] == null ? null : DateTime.tryParse('${d['firstSessionAt']}')?.toLocal();
  final counted = d['streakCountedToday'] == true;
  Widget row(String l, String v) => Padding(padding: const EdgeInsets.symmetric(vertical: 5), child: Row(children: [Expanded(child: Text(l, style: const TextStyle(color: C.muted, fontSize: 14))), Text(v, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14))]));
  return Container(padding: const EdgeInsets.fromLTRB(16, 12, 16, 12), decoration: BoxDecoration(color: const Color(0xFF1C1C1E), borderRadius: BorderRadius.circular(18)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    const Text('Your journey', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
    const SizedBox(height: 4),
    row('First timer started', first == null ? 'Not yet' : DateFormat('d MMM yyyy').format(first)),
    row('Today', goalH > 0 ? '${_dur(today)} of ${goalH}h' : _dur(today)),
    row('Last 7 days', _dur(week)),
    row('Sessions finished', '${(d['sessionsCount'] as num?)?.toInt() ?? 0}'),
    row('Longest session', _dur((d['longestSessionSeconds'] as num?)?.toInt() ?? 0)),
    const SizedBox(height: 6),
    Text(counted ? 'Today counts for your streak. Come back tomorrow to keep it going.' : 'Study at least 1 minute today to add a day to your streak. A session under 1 minute does not count.', style: TextStyle(fontSize: 12.5, height: 1.35, color: counted ? C.green : const Color(0xFFFFC857))),
  ]));
}

class AchievementsScreen extends ConsumerWidget {
  const AchievementsScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = ref.watch(achievementsProvider);
    final name = ref.watch(authProvider)?['name'] ?? '';
    return Scaffold(
      body: Stack(children: [
        AppBg(glow: true, child: AsyncView(value: a, onRetry: () => ref.invalidate(achievementsProvider), builder: (d) {
          final ms = List<Map<String, dynamic>>.from(d['milestones']);
          final streak = (d['streak'] as num).toInt();
          final mins = (d['latestMinutes'] as num).toInt();
          Widget stat(Widget icon, String l, String v) => Expanded(child: Container(constraints: const BoxConstraints(minHeight: 86), margin: const EdgeInsets.symmetric(horizontal: 4), decoration: BoxDecoration(color: const Color(0xFF1C1C1E), borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.transparent)), child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [icon, Text(l, style: const TextStyle(fontSize: 11, color: C.muted)), Text(v, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15))])));
          const icons = [Icon(Icons.check_circle, color: C.green, size: 30), Icon(Icons.military_tech, color: C.gold, size: 32), Icon(Icons.verified_user_outlined, color: C.gold, size: 30)];
          return ListView(padding: const EdgeInsets.fromLTRB(32, 12, 32, 130), children: [
            Row(children: [const MascotAvatar(size: 56), const SizedBox(width: 10), const Text('Study Shield', style: TextStyle(fontSize: 23, fontWeight: FontWeight.w700))]),
            const SizedBox(height: 16),
            Text('${ref.watch(authProvider)?['name'] ?? ''}', style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
            Text('${ref.watch(authProvider)?['email'] ?? ''}'.contains('guest.studylock.app') ? 'Guest account' : '${ref.watch(authProvider)?['email'] ?? ''}', style: const TextStyle(color: C.muted)),
            if (ref.watch(authProvider)?['createdAt'] != null) Text('Focusing since ${DateFormat('MMM, yyyy').format(DateTime.parse('${ref.watch(authProvider)?['createdAt']}').toLocal())}', style: const TextStyle(color: C.muted)),
            if (!ref.watch(isProProvider)) Container(margin: const EdgeInsets.only(top: 14), padding: const EdgeInsets.all(18), decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(22)), child: Row(children: [
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [const Text('Study Shield', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)), const SizedBox(width: 8), Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2), decoration: BoxDecoration(color: C.gold, borderRadius: BorderRadius.circular(12)), child: const Text('PRO', style: TextStyle(color: Color(0xFF2B2200), fontWeight: FontWeight.w800)))]),
                const SizedBox(height: 8),
                const Text('Unlock 2x focus with strict mode and more features.', style: TextStyle(fontSize: 15, height: 1.3)),
                const SizedBox(height: 10),
                InkWell(onTap: () => context.push('/pro'), child: const Text('Upgrade to Pro', style: TextStyle(color: C.green, fontSize: 16, fontWeight: FontWeight.w600, decoration: TextDecoration.underline))),
              ])),
              const Mascot(size: 84),
            ])),
            const SizedBox(height: 14),
            const Row(children: [Icon(Icons.emoji_events, color: C.gold, size: 36), SizedBox(width: 10), Text('Achievements', style: TextStyle(fontSize: 30, fontWeight: FontWeight.w700))]),
            const SizedBox(height: 14),
            Container(constraints: const BoxConstraints(minHeight: 82), padding: const EdgeInsets.symmetric(horizontal: 18), decoration: BoxDecoration(color: const Color(0xFF1C1C1E), borderRadius: BorderRadius.circular(18), border: Border.all(color: Colors.transparent)), child: Row(children: [
              const Icon(Icons.local_fire_department, size: 46, color: Color(0xFFFF6A2A)), const SizedBox(width: 14),
              Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Day $streak Streak', style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: Color(0xFFC8FF6A))), Text('$streak Days Focused', style: const TextStyle(color: C.green, fontSize: 14))]),
            ])),
            const SizedBox(height: 12),
            Row(children: [
              stat(const Icon(Icons.timer_outlined, color: C.green), 'Total Focus', _hours((d['totalFocusSeconds'] as num).toInt())),
              stat(const Icon(Icons.speed, color: C.green), 'Focus Score', d['focusScore'] == null ? '—' : '${d['focusScore']}%'),
              stat(const Icon(Icons.star, color: C.gold), 'Milestones', '${d['milestoneCount']}'),
            ]),
            const SizedBox(height: 12),
            _journey(d, ref),
            const SizedBox(height: 16),
            const Text('Milestones', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            for (var i = 0; i < ms.length; i++)
              Container(constraints: const BoxConstraints(minHeight: 84), margin: const EdgeInsets.only(bottom: 10), padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10), decoration: BoxDecoration(color: const Color(0xFF1C1C1E), borderRadius: BorderRadius.circular(18), border: Border.all(color: Colors.transparent)), child: Row(children: [
                ms[i]['unlocked'] == true ? icons[i] : const Icon(Icons.lock_outline, color: C.muted, size: 28),
                const SizedBox(width: 12),
                Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [Text('${ms[i]['title']}', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: ms[i]['unlocked'] == true ? Colors.white : C.muted)), Text(ms[i]['unlocked'] == true ? '${ms[i]['subtitle']}' : '${ms[i]['hint'] ?? 'Locked'}', style: const TextStyle(fontSize: 12, color: C.muted))])),
                OutlinedButton(onPressed: ms[i]['unlocked'] == true ? () => Share.share('I unlocked "${ms[i]['title']}" on Study Shield!') : null, style: OutlinedButton.styleFrom(foregroundColor: C.green, side: BorderSide(color: C.green.withOpacity(.4)), minimumSize: const Size(64, 36), padding: const EdgeInsets.symmetric(horizontal: 12), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))), child: const Text('Share', style: TextStyle(fontSize: 12))),
              ])),
            if (mins > 0) Container(margin: const EdgeInsets.symmetric(horizontal: 30), padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: const Color(0xFF0B1A0E), borderRadius: BorderRadius.circular(16), border: Border.all(color: C.green.withOpacity(.4)), boxShadow: [BoxShadow(color: C.green.withOpacity(.3), blurRadius: 18)]), child: Row(children: [
              const Mascot(size: 50), const SizedBox(width: 8),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)), Text('I Focused for $mins Minutes', style: const TextStyle(color: C.green, fontWeight: FontWeight.w600, fontSize: 13))])),
            ])),
          ]);
        })),
        const NavBar(1),
      ]),
    );
  }
}
