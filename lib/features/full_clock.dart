import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../core/flip_clock.dart';
import '../services/blocker_service.dart';
import '../services/timer_service.dart';

/// Seconds shown on the clock: the real running timer, the break, or the planned length when idle.
int clockSeconds(TimerState t) => t.onBreak ? t.breakSeconds : (t.running ? t.seconds : t.durationSec);

/// Full-screen flip clock: black screen, only big flip cards. Screen stays on and system bars are hidden while it is open.
class FullFlipClock extends ConsumerStatefulWidget {
  final bool showClose; // true when opened with the button (not by rotating the phone)
  const FullFlipClock({super.key, this.showClose = false});
  @override
  ConsumerState<FullFlipClock> createState() => _FullFlipClockState();
}

class _FullFlipClockState extends ConsumerState<FullFlipClock> {
  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    Blocker.keepScreenOn(true);
    if (widget.showClose) SystemChrome.setPreferredOrientations([DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
  }

  @override
  void dispose() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setPreferredOrientations(DeviceOrientation.values);
    Blocker.keepScreenOn(false);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final secs = clockSeconds(ref.watch(timerProvider));
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(children: [
        Positioned.fill(child: SafeArea(child: LayoutBuilder(builder: (_, box) {
          final scale = (box.maxHeight * .62 / 1.45) / 64.0; // card height ~62% of the screen height
          return Center(child: FlipClock(seconds: secs, scale: scale));
        }))),
        if (widget.showClose)
          Positioned(top: 8, right: 8, child: SafeArea(child: IconButton(tooltip: 'Exit full screen', onPressed: () => context.pop(), icon: const Icon(Icons.fullscreen_exit, color: Colors.white54, size: 30)))),
      ]),
    );
  }
}

/// Route '/clock': opened from the full-screen button on Home, forces landscape.
class FullClockScreen extends StatelessWidget {
  const FullClockScreen({super.key});
  @override
  Widget build(BuildContext context) => const FullFlipClock(showClose: true);
}
