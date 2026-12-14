import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:google_fonts/google_fonts.dart';

/// Flip clock: one dark card (#1F1F1F) per digit, white bold condensed digits, a thin split line across the middle,
/// small gap inside a pair (HH MM SS), bigger gap between pairs (the gap is the colon). A digit flips (top half folds
/// down, bottom half lands) every time it changes. Shows HH:MM:SS from 1 hour, otherwise MM:SS.
class FlipClock extends StatelessWidget {
  final int seconds;
  final double scale; // 1 = Home screen size
  final bool animate; // false for static previews
  const FlipClock({super.key, required this.seconds, this.scale = 1, this.animate = true});

  @override
  Widget build(BuildContext context) {
    final s = seconds < 0 ? 0 : seconds;
    final h = s ~/ 3600, m = (s % 3600) ~/ 60, sec = s % 60;
    String two(int v) => v.toString().padLeft(2, '0');
    final groups = <String>[if (h > 0) two(h), two(m), two(sec)];
    return LayoutBuilder(builder: (_, box) {
      final inner = 5.0 * scale, gap = 18.0 * scale;
      final digits = groups.length * 2;
      final fixed = groups.length * inner + (groups.length - 1) * gap;
      final maxW = box.maxWidth.isFinite ? box.maxWidth : 340.0;
      final w = math.min(64.0 * scale, (maxW - fixed) / digits); // never wider than the screen
      final hgt = w * 1.45;
      return Center(
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          for (var g = 0; g < groups.length; g++) ...[
            if (g > 0) SizedBox(width: gap),
            for (var k = 0; k < 2; k++) ...[
              if (k == 1) SizedBox(width: inner),
              // key counts from the right, so seconds / minutes keep their state when the hour cards appear or go away
              _FlipCard(key: ValueKey('c${groups.length - 1 - g}_$k'), digit: groups[g][k], width: w, height: hgt, animate: animate),
            ],
          ],
        ]),
      );
    });
  }
}

/// A full card face with the digit exactly centred (glyph-aware, so the split line cuts the digit in the middle).
class _Face extends StatefulWidget {
  final String digit;
  final double width, height;
  const _Face(this.digit, this.width, this.height);
  @override
  State<_Face> createState() => _FaceState();
}

class _FaceState extends State<_Face> {
  @override
  void initState() {
    super.initState();
    PaintingBinding.instance.systemFonts.addListener(_fontsChanged); // repaint when the web font arrives
  }

  void _fontsChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    PaintingBinding.instance.systemFonts.removeListener(_fontsChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(size: Size(widget.width, widget.height), painter: _FacePainter(widget.digit));
}

class _FacePainter extends CustomPainter {
  final String digit;
  _FacePainter(this.digit);
  static const _capRatio = .70; // cap height of Bebas Neue digits / font size

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRRect(RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(size.width * .12)), Paint()..color = const Color(0xFF1F1F1F));
    final fs = math.min(size.height * .74 / _capRatio * .9, size.width * 1.35);
    final tp = TextPainter(
      text: TextSpan(text: digit, style: GoogleFonts.bebasNeue(fontSize: fs, color: Colors.white, height: 1.0, fontWeight: FontWeight.w700)),
      textDirection: TextDirection.ltr,
    )..layout();
    final capH = fs * _capRatio;
    final baseline = tp.computeDistanceToActualBaseline(TextBaseline.alphabetic);
    final top = (size.height + capH) / 2 - baseline; // put the baseline so the digit is centred
    tp.paint(canvas, Offset((size.width - tp.width) / 2, top));
  }

  @override
  bool shouldRepaint(_FacePainter o) => o.digit != digit;
}

class _FlipCard extends StatefulWidget {
  final String digit;
  final double width, height;
  final bool animate;
  const _FlipCard({super.key, required this.digit, required this.width, required this.height, required this.animate});
  @override
  State<_FlipCard> createState() => _FlipCardState();
}

class _FlipCardState extends State<_FlipCard> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 600));
  late String _prev = widget.digit, _cur = widget.digit;

  @override
  void didUpdateWidget(covariant _FlipCard old) {
    super.didUpdateWidget(old);
    if (widget.digit == _cur) return;
    _prev = _cur;
    _cur = widget.digit;
    if (widget.animate) {
      _c.forward(from: 0);
    } else {
      _prev = _cur;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  /// Top or bottom half of a face (the face is clipped, not scaled).
  Widget _half(String d, bool top) => SizedBox(
        width: widget.width, height: widget.height / 2,
        child: ClipRect(child: OverflowBox(
          alignment: top ? Alignment.topCenter : Alignment.bottomCenter,
          minWidth: widget.width, maxWidth: widget.width, minHeight: widget.height, maxHeight: widget.height,
          child: _Face(d, widget.width, widget.height),
        )),
      );

  Matrix4 _rot(double a) => Matrix4.identity()..setEntry(3, 2, -0.004)..rotateX(a);

  @override
  Widget build(BuildContext context) {
    final w = widget.width, h = widget.height;
    return SizedBox(
      width: w, height: h,
      child: AnimatedBuilder(animation: _c, builder: (_, __) {
        final v = _c.value;
        final flipping = _c.isAnimating && _prev != _cur;
        return Stack(children: [
          Positioned(top: 0, child: _half(_cur, true)), // new top, revealed while the old top folds down
          Positioned(bottom: 0, child: _half(flipping ? _prev : _cur, false)), // old bottom until the new bottom lands
          if (flipping && v < .5)
            Positioned(top: 0, child: Transform(alignment: Alignment.bottomCenter, transform: _rot(-math.pi / 2 * Curves.easeIn.transform(v / .5)), child: _half(_prev, true))),
          if (flipping && v >= .5)
            Positioned(bottom: 0, child: Transform(alignment: Alignment.topCenter, transform: _rot(math.pi / 2 * (1 - Curves.easeOut.transform((v - .5) / .5))), child: _half(_cur, false))),
          Positioned(left: 0, right: 0, top: h / 2 - math.max(.8, h * .008), child: Container(height: math.max(1.6, h * .016), color: const Color(0xFF050505))), // thin split line
        ]);
      }),
    );
  }
}
