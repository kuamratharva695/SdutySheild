import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Flip clock: dark cards, white condensed digits, split line in the middle, digits flip when they change.
class FlipClock extends StatelessWidget {
  final int seconds;
  const FlipClock({super.key, required this.seconds});

  @override
  Widget build(BuildContext context) {
    final s = seconds < 0 ? 0 : seconds;
    final h = s ~/ 3600, m = (s % 3600) ~/ 60, sec = s % 60;
    final groups = <int>[if (h > 0) h, m, sec];
    return LayoutBuilder(builder: (_, box) {
      final digits = groups.length * 2;
      final gap = 6.0, groupGap = 18.0;
      final totalGaps = groups.length * gap + (groups.length - 1) * groupGap;
      final w = ((box.maxWidth - totalGaps) / digits).clamp(24.0, 92.0);
      final hgt = w * 1.42;
      Widget pair(int v) => Row(mainAxisSize: MainAxisSize.min, children: [
            _FlipCard(value: v ~/ 10, width: w, height: hgt),
            SizedBox(width: gap),
            _FlipCard(value: v % 10, width: w, height: hgt),
          ]);
      return Row(mainAxisAlignment: MainAxisAlignment.center, mainAxisSize: MainAxisSize.min, children: [
        for (var i = 0; i < groups.length; i++) ...[
          if (i > 0) SizedBox(width: groupGap),
          pair(groups[i]),
        ],
      ]);
    });
  }
}

class _FlipCard extends StatefulWidget {
  final int value;
  final double width, height;
  const _FlipCard({required this.value, required this.width, required this.height});
  @override
  State<_FlipCard> createState() => _FlipCardState();
}

class _FlipCardState extends State<_FlipCard> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 520), value: 1);
  late int _prev = widget.value, _cur = widget.value;

  @override
  void didUpdateWidget(covariant _FlipCard old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value) {
      _prev = old.value;
      _cur = widget.value;
      _c.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Widget _face(int d) => Container(
        width: widget.width, height: widget.height, alignment: Alignment.center,
        decoration: BoxDecoration(color: const Color(0xFF1F1F1F), borderRadius: BorderRadius.circular(widget.width * .1)),
        child: Text('$d', style: GoogleFonts.bebasNeue(fontSize: widget.height * .82, height: 1, color: Colors.white)),
      );

  Widget _half(int d, {required bool top}) => SizedBox(
        width: widget.width, height: widget.height / 2,
        child: ClipRect(child: Align(alignment: top ? Alignment.topCenter : Alignment.bottomCenter, heightFactor: .5, child: _face(d))),
      );

  Matrix4 _rot(double a) => Matrix4.identity()..setEntry(3, 2, 0.0025)..rotateX(a);

  @override
  Widget build(BuildContext context) => SizedBox(
        width: widget.width, height: widget.height,
        child: AnimatedBuilder(animation: _c, builder: (_, __) {
          final t = _c.value;
          final idle = t >= 1;
          return Stack(children: [
            Positioned(top: 0, child: _half(idle ? _cur : _cur, top: true)),
            Positioned(bottom: 0, child: _half(idle ? _cur : _prev, top: false)),
            if (!idle && t < .5)
              Positioned(top: 0, child: Transform(alignment: Alignment.bottomCenter, transform: _rot(-math.pi / 2 * (t / .5)), child: _half(_prev, top: true))),
            if (!idle && t >= .5)
              Positioned(bottom: 0, child: Transform(alignment: Alignment.topCenter, transform: _rot(math.pi / 2 * (1 - (t - .5) / .5)), child: _half(_cur, top: false))),
            Positioned(left: 0, right: 0, top: widget.height / 2 - .75, child: Container(height: 1.5, color: const Color(0xAA000000))),
          ]);
        }),
      );
}
