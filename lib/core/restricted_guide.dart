import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'theme/app_theme.dart';
import 'ui.dart';

/// Small looping "video": App info -> tap the 3 dots -> tap "Allow restricted settings" -> allowed.
/// Drawn with Flutter widgets (no video file). Same story as the HTML guide.
class RestrictedGuide extends StatefulWidget {
  const RestrictedGuide({super.key});
  @override
  State<RestrictedGuide> createState() => _RgState();
}

class _RgState extends State<RestrictedGuide> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 10))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  // 0..1 progress of t between a and b, eased
  double _p(double t, double a, double b) => Curves.easeInOut.transform(((t - a) / (b - a)).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (_, __) {
          final t = _c.value;
          // finger path (inside a 210 x 330 phone)
          const start = Offset(105, 270), dots = Offset(192, 30), item = Offset(120, 82);
          Offset f;
          if (t < .12) {
            f = start;
          } else if (t < .30) {
            f = Offset.lerp(start, dots, _p(t, .12, .30))!;
          } else if (t < .48) {
            f = Offset.lerp(dots, item, _p(t, .38, .48))!;
          } else {
            f = item;
          }
          final tapDots = t > .32 && t < .38, tapItem = t > .50 && t < .56;
          final menu = t > .34 && t < .58;
          final allowed = t >= .58 && t < .92;
          final fingerOn = t > .06 && t < .60;
          final step = t < .32 ? 1 : (t < .56 ? 2 : 3);
          Widget label(int n, String a, String b) => Padding(padding: const EdgeInsets.symmetric(vertical: 3), child: Row(children: [
                CircleAvatar(radius: 11, backgroundColor: step == n ? C.green : const Color(0xFF2A2C2B), child: Text('$n', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: step == n ? C.ink : C.muted))),
                const SizedBox(width: 10),
                Expanded(child: Text.rich(TextSpan(children: [TextSpan(text: a, style: TextStyle(fontWeight: FontWeight.w700, color: step == n ? Colors.white : C.muted)), TextSpan(text: '  $b', style: const TextStyle(fontSize: 12, color: C.muted))]), style: const TextStyle(fontSize: 14))),
              ]));
          return Column(mainAxisSize: MainAxisSize.min, children: [
            SizedBox(height: 250, child: FittedBox(child: Container(
              width: 210, height: 330, clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(color: const Color(0xFF101112), borderRadius: BorderRadius.circular(26), border: Border.all(color: const Color(0xFF2A2C2B), width: 5)),
              child: Stack(children: [
                const Positioned(left: 12, top: 14, child: Row(children: [Icon(Icons.arrow_back, size: 18, color: Colors.white), SizedBox(width: 8), Text('App info', style: TextStyle(fontSize: 14))])),
                Positioned(right: 10, top: 12, child: Container(width: 26, height: 26, decoration: BoxDecoration(shape: BoxShape.circle, color: tapDots ? Colors.white24 : Colors.transparent), child: const Icon(Icons.more_vert, size: 20, color: Colors.white))),
                const Positioned(left: 0, right: 0, top: 54, child: Column(children: [Mascot(size: 58), SizedBox(height: 6), Text('Study Shield', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)), Text('Version 1.0.2', style: TextStyle(fontSize: 10, color: C.muted))])),
                Positioned(left: 10, right: 10, top: 150, child: Row(children: [for (final x in const [(Icons.folder_open, 'Open'), (Icons.cancel_outlined, 'Force stop'), (Icons.delete_outline, 'Uninstall')]) Expanded(child: Container(margin: const EdgeInsets.symmetric(horizontal: 3), height: 54, decoration: BoxDecoration(color: const Color(0xFF1B1C1C), borderRadius: BorderRadius.circular(12)), child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(x.$1, size: 17), const SizedBox(height: 3), Text(x.$2, style: const TextStyle(fontSize: 9))])))])),
                Positioned(left: 10, right: 10, top: 220, child: Container(padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: const Color(0xFF1B1C1C), borderRadius: BorderRadius.circular(12)), child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Manage notifications', style: TextStyle(fontSize: 11)), SizedBox(height: 14), Text('Permissions', style: TextStyle(fontSize: 11)), SizedBox(height: 14), Text('Battery usage', style: TextStyle(fontSize: 11))]))),
                if (menu) Positioned(right: 8, top: 40, child: Container(width: 150, padding: const EdgeInsets.symmetric(vertical: 4), decoration: BoxDecoration(color: const Color(0xFF2F3030), borderRadius: BorderRadius.circular(10), boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 14)]), child: Container(height: 34, alignment: Alignment.centerLeft, padding: const EdgeInsets.symmetric(horizontal: 12), color: tapItem ? Colors.white24 : Colors.transparent, child: const Text('Allow restricted settings', style: TextStyle(fontSize: 11.5))))),
                if (allowed) Positioned(left: 16, right: 16, bottom: 26, child: Container(padding: const EdgeInsets.symmetric(vertical: 9), alignment: Alignment.center, decoration: BoxDecoration(color: const Color(0xFF2A2C2B), borderRadius: BorderRadius.circular(18)), child: const Text('Restricted settings allowed ✓', style: TextStyle(fontSize: 11.5, color: Color(0xFFC9F5B3))))),
                if (fingerOn) Positioned(left: f.dx - 20, top: f.dy - 20, child: Container(width: 40, height: 40, decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: (tapDots || tapItem) ? .55 : .3), border: Border.all(color: Colors.white, width: 2)), transform: Matrix4.identity()..scaleByDouble((tapDots || tapItem) ? .82 : 1.0 + .03 * math.sin(t * 40), (tapDots || tapItem) ? .82 : 1.0 + .03 * math.sin(t * 40), 1.0, 1.0))),
              ]),
            ))),
            const SizedBox(height: 8),
            label(1, 'Open App Info', 'then tap the 3 dots (top right)'),
            label(2, 'Tap “Allow restricted settings”', ''),
            label(3, 'Come back to Study Shield', 'it moves on by itself'),
          ]);
        },
      );
}
