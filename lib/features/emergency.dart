import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../services/timer_service.dart';

/// Emergency Unlock: 60 s countdown + 3 warnings, then unlock (streak -1, saved to backend).
class EmergencyDialog extends ConsumerStatefulWidget {
  const EmergencyDialog({super.key});
  @override
  ConsumerState<EmergencyDialog> createState() => _Em();
}

class _Em extends ConsumerState<EmergencyDialog> {
  int _left = 60;
  Timer? _t;
  bool _busy = false;
  static const _warn = ['Warning 1/3: Unlocking now will cost you 1 streak.', 'Warning 2/3: This session will be saved as "emergency unlock".', 'Warning 3/3: Are you sure? Your focus will be reset.'];

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_left <= 1) _t?.cancel();
      if (mounted) setState(() => _left = _left > 0 ? _left - 1 : 0);
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shown = _left > 40 ? 1 : (_left > 20 ? 2 : 3);
    return AlertDialog(
      title: const Text('Emergency Unlock'),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Center(child: Text('$_left', style: const TextStyle(fontSize: 54, fontWeight: FontWeight.bold, color: Colors.redAccent))),
        for (var i = 0; i < shown; i++) Padding(padding: const EdgeInsets.only(bottom: 6), child: Text(_warn[i], style: const TextStyle(fontSize: 13))),
        LinearProgressIndicator(value: (60 - _left) / 60),
      ]),
      actions: [
        TextButton(onPressed: _busy ? null : () => Navigator.pop(context), child: const Text('Stay focused')),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(110, 44), backgroundColor: Colors.redAccent),
          onPressed: _left > 0 || _busy ? null : () async {
            setState(() => _busy = true);
            final nav = Navigator.of(context);
            final router = GoRouter.of(context);
            await ref.read(timerProvider.notifier).emergencyUnlock();
            nav.pop();
            router.go('/home');
          },
          child: const Text('Unlock'),
        ),
      ],
    );
  }
}
