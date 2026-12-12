import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../core/providers.dart';
import '../core/theme/app_theme.dart';
import '../core/ui.dart';
import '../core/widgets.dart';

const _quiz = <Map<String, Object>>[
  {'key': 'hear', 'q': 'How did you hear about Study Lock?', 'opts': ['Google / Chrome ads', 'YouTube', 'Friends / Family', 'Play Store', 'ChatGPT', 'WhatsApp', 'Instagram / Facebook', 'Reddit']},
  {'key': 'exam', 'q': 'Are you preparing for any exam?', 'opts': ['Yes', 'No']},
  {'key': 'distraction', 'q': 'Which is your biggest distraction?', 'opts': ['Shorts and reels', 'YouTube videos', 'Texting', 'Mobile games', 'Notifications']},
  {'key': 'screenTime', 'q': 'What is your screen time?', 'opts': ['Under 3 hours', '3–6 hours', '6–9 hours', '9–12 hours', '12+ hours']},
  {'key': 'phoneProblems', 'q': 'What problems are you facing due to your phone?', 'opts': ['Unable to score more in exams', 'Wasting my important time', 'Weakening my focus', 'Lack of sleep', 'Lack of energy']},
  {'key': 'remember', 'q': 'Do you even remember what you watch on your phone 6 hours ago?', 'opts': ["No, I don't", 'Yes, but only a few things']},
  {'key': 'studyGoal', 'q': "Ready to focus? What's your study goal?", 'opts': ['2 hr', '4 hr', '6 hr', '8 hr']},
  {'key': 'schedule', 'q': 'Set up your first study schedule', 'opts': ['Morning', 'Afternoon', 'Evening', 'Night'], 'sub': ['6 AM - 8 AM', '2 PM - 4 PM', '6 PM - 8 PM', '8 PM - 10 PM']},
  {'key': 'studyTime', 'q': 'How much time do you want to study today?', 'opts': ['30 Minutes', '1 Hour', '2 Hours', '3 Hours', 'Custom Time']},
];
const _mins = {'30 Minutes': 30, '1 Hour': 60, '2 Hours': 120, '3 Hours': 180};

class QuizScreen extends ConsumerStatefulWidget {
  final int index;
  const QuizScreen({super.key, required this.index});
  @override
  ConsumerState<QuizScreen> createState() => _Qz();
}

class _Qz extends ConsumerState<QuizScreen> {
  int? _sel;
  bool _busy = false;
  Map<String, Object> get q => _quiz[widget.index];
  List<String> get opts => List<String>.from(q['opts'] as List);

  Future<void> _next() async {
    final key = q['key'] as String;
    final label = opts[_sel!];
    Object value = label;
    if (key == 'studyTime') {
      if (label == 'Custom Time') {
        final c = TextEditingController(text: '45');
        final v = await showDialog<int>(context: context, builder: (d) => AlertDialog(title: const Text('Study minutes'), content: TextField(controller: c, keyboardType: TextInputType.number, autofocus: true), actions: [TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancel')), TextButton(onPressed: () => Navigator.pop(d, int.tryParse(c.text)), child: const Text('OK'))]));
        if (v == null || v < 5 || v > 360) return toast(context, 'Enter 5 to 360 minutes');
        value = v;
      } else {
        value = _mins[label]!;
      }
    }
    setState(() => _busy = true);
    try {
      final last = widget.index == _quiz.length - 1;
      await ref.read(repoProvider).saveOnboarding({key: value, if (last) 'completed': true});
      if (!mounted) return;
      if (last) {
        ref.invalidate(onboardingProvider);
        context.go('/slides/0');
      } else {
        context.go('/quiz/${widget.index + 1}');
      }
    } catch (e) {
      if (mounted) toast(context, e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _icon(int i) {
    if (widget.index != 0) return const SizedBox.shrink();
    const pk = ['google', 'com.google.android.youtube', '', 'com.android.vending', 'com.openai.chatgpt', 'com.whatsapp', 'com.instagram.android', 'com.reddit.frontpage'];
    return Padding(padding: const EdgeInsets.only(right: 14), child: i == 2 ? const CircleAvatar(radius: 19, backgroundColor: Color(0xFF1D3A28), child: Icon(Icons.groups, color: C.green, size: 22)) : (i == 4 ? const _ChatGpt() : BrandIcon(pk[i], size: 38, bundled: true)));
  }

  @override
  Widget build(BuildContext context) {
    final i = widget.index;
    final plain = !(i == 0 || i == 7 || i == 8);
    final sub = q['sub'] == null ? null : List<String>.from(q['sub'] as List);
    final remember = i == 5;
    final compact = opts.length > 6;
    return Scaffold(
      body: AppBg(plain: plain, child: Padding(padding: const EdgeInsets.fromLTRB(22, 16, 22, 28), child: Column(children: [
        Row(children: [Expanded(child: ClipRRect(borderRadius: BorderRadius.circular(4), child: LinearProgressIndicator(value: (i + 1) / _quiz.length, minHeight: 8, backgroundColor: const Color(0xFF2A2B2C), color: const Color(0xFF5BD65A)))), const VoiceToggle()]),
        const SizedBox(height: 18),
        Row(children: [
          const MascotAvatar(size: 72), const SizedBox(width: 10),
          Expanded(child: remember ? const Bubble([['Do you even remember what you watch on your phone ', false], ['6 hours', 'red'], [' ago?', false]], fs: 16) : Bubble([[q['q'] as String, false]], fs: plain ? 16 : 18)),
        ]),
        const SizedBox(height: 26),
        Expanded(child: ListView(children: [
          for (var k = 0; k < opts.length; k++)
            Padding(padding: EdgeInsets.only(bottom: compact ? 7 : 10), child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () => setState(() => _sel = k),
              child: Container(
                constraints: BoxConstraints(minHeight: compact ? 50 : 58), padding: EdgeInsets.symmetric(horizontal: 20, vertical: compact ? 5 : 8),
                decoration: BoxDecoration(color: _sel == k ? null : C.card, gradient: _sel == k ? const LinearGradient(colors: [Color(0xFF1F3D17), Color(0xFF16260F)]) : null, borderRadius: BorderRadius.circular(20), border: Border.all(color: _sel == k ? const Color(0xFF6BCB4B) : Colors.transparent, width: 2)),
                child: Row(children: [
                  _icon(k),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(opts[k], style: TextStyle(fontSize: plain ? 15 : 17, fontWeight: FontWeight.w600)), if (sub != null) Text(sub[k], style: const TextStyle(fontSize: 13, color: Color(0xFFCFD3CF)))])),
                  _sel == k ? const CircleAvatar(radius: 13, backgroundColor: Color(0xFF7CE04A), child: Icon(Icons.check, size: 16, color: C.ink)) : Container(width: 26, height: 26, decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: const Color(0xFF8E8E93), width: 2))),
                ]),
              ),
            )),
        ])),
        BigButton(i == _quiz.length - 1 ? 'Start Study  →' : 'Continue', _sel == null || _busy ? null : _next, kind: _sel == null ? 3 : (i == 6 ? 1 : 0)),
      ]))),
    );
  }
}

class _ChatGpt extends StatelessWidget {
  const _ChatGpt();
  @override
  Widget build(BuildContext context) => Image.asset('assets/images/brand_chatgpt.png', width: 38, height: 38, errorBuilder: (_, __, ___) => _old());

  Widget _old() => Consumer(builder: (c, ref, _) {
        final m = (ref.watch(installedAppsProvider).valueOrNull ?? []).where((a) => a.pkg == 'com.openai.chatgpt');
        if (m.isNotEmpty && m.first.icon != null) return ClipRRect(borderRadius: BorderRadius.circular(9), child: Image.memory(m.first.icon!, width: 38, height: 38));
        return Container(width: 38, height: 38, decoration: BoxDecoration(color: const Color(0xFF10A37F), borderRadius: BorderRadius.circular(9)), child: const Icon(Icons.bubble_chart, color: Colors.white, size: 24));
      });
}
