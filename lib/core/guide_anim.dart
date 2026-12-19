import 'package:material_ui/material_ui.dart';
import 'theme/app_theme.dart';
import 'ui.dart';

/// A small looping "video" drawn in code (no video file): a fake Android Settings screen and a finger that taps the exact thing.
/// Uses the real Study Shield logo (Mascot = splash.png) and the real names shown by Android:
/// the app is "Study Shield" in App info, and the Accessibility service is "Study Shield Blocker".
/// The same scenes exist in Kotlin (GuideAnimView.kt) for the floating guide on top of Android Settings.

enum GT { none, row, toggle, dots, menu, btn }

class GRow {
  final String text, sub;
  final bool toggle, on, logo;
  const GRow(this.text, {this.sub = '', this.toggle = false, this.on = false, this.logo = false});
}

class GFrame {
  final String header, cap;
  final List<GRow> rows;
  final GT hit;
  final int idx;
  final bool dots, logoHeader;
  final String? menu, dialogTitle, dialogBtn, done;
  const GFrame(this.header, this.cap, {this.rows = const [], this.hit = GT.none, this.idx = 0, this.dots = false, this.logoHeader = false, this.menu, this.dialogTitle, this.dialogBtn, this.done});
}

const _list = [GRow('Accessibility Menu'), GRow('Accessibility button'), GRow('Downloaded apps')];
const _dl = [GRow('Study Shield Blocker', sub: 'Off', logo: true)];
const _page = [GRow('Study Shield Blocker', toggle: true), GRow('Shortcut', sub: 'Off', toggle: true), GRow('App info')];
const _pageOn = [GRow('Study Shield Blocker', toggle: true, on: true), GRow('Shortcut', sub: 'Off', toggle: true), GRow('App info')];
const _appRows = [GRow('Manage notifications'), GRow('Permissions')];

const guideScenes = <String, List<GFrame>>{
  // tap Study Shield Blocker once so Android shows its "Restricted setting" box
  'guide_restricted_a': [
    GFrame('Accessibility', '1. Tap Downloaded apps', rows: _list, hit: GT.row, idx: 2),
    GFrame('Downloaded apps', '2. Tap Study Shield Blocker', rows: _dl, hit: GT.row, idx: 0),
    GFrame('Study Shield Blocker', '3. Turn the switch ON', rows: _page, hit: GT.toggle, idx: 0),
    GFrame('Study Shield Blocker', '4. Tap Close, then come back', rows: _page, hit: GT.btn, dialogTitle: 'App was denied access', dialogBtn: 'Close'),
  ],
  // App info -> 3 dots -> Allow restricted settings
  'guide_restricted': [
    GFrame('App info', '1. Tap the 3 dots (top right)', rows: _appRows, hit: GT.dots, dots: true, logoHeader: true),
    GFrame('App info', '2. Tap Allow restricted settings', rows: _appRows, hit: GT.menu, dots: true, logoHeader: true, menu: 'Allow restricted settings'),
    GFrame('App info', '3. Come back to Study Shield', rows: _appRows, dots: true, logoHeader: true, done: 'Restricted settings allowed ✓'),
  ],
  // final step: switch Accessibility ON
  'guide_accessibility': [
    GFrame('Accessibility', '1. Tap Downloaded apps', rows: _list, hit: GT.row, idx: 2),
    GFrame('Downloaded apps', '2. Tap Study Shield Blocker', rows: _dl, hit: GT.row, idx: 0),
    GFrame('Study Shield Blocker', '3. Turn the switch ON', rows: _page, hit: GT.toggle, idx: 0),
    GFrame('Study Shield Blocker', '4. Tap Allow', rows: _page, hit: GT.btn, dialogTitle: 'Use Study Shield Blocker?', dialogBtn: 'Allow'),
    GFrame('Study Shield Blocker', '5. Done! Come back', rows: _pageOn, done: 'Accessibility is ON ✓'),
  ],
};

const double _gw = 210, _gh = 290, _rowH = 46;

class GuideAnim extends StatefulWidget {
  final String scene;
  const GuideAnim(this.scene, {super.key});
  @override
  State<GuideAnim> createState() => _GaState();
}

class _GaState extends State<GuideAnim> with SingleTickerProviderStateMixin {
  late final List<GFrame> _f = guideScenes[widget.scene] ?? const [];
  late final AnimationController _c = AnimationController(vsync: this, duration: Duration(milliseconds: 2800 * (_f.isEmpty ? 1 : _f.length)))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  double _rowTop(GFrame f, int i) => (f.logoHeader ? 140.0 : 50.0) + i * _rowH;

  Offset? _target(GFrame f) {
    switch (f.hit) {
      case GT.row:
        return Offset(_gw / 2, _rowTop(f, f.idx) + 21);
      case GT.toggle:
        return Offset(169, _rowTop(f, f.idx) + 21);
      case GT.dots:
        return const Offset(187, 25);
      case GT.menu:
        return const Offset(120, 63);
      case GT.btn:
        return const Offset(148, 173);
      case GT.none:
        return null;
    }
  }

  Widget _row(GFrame f, int i, GRow r, double p, bool tapping) {
    final hl = f.hit == GT.row && f.idx == i && tapping;
    final on = r.on || (f.hit == GT.toggle && f.idx == i && p > .6);
    return Positioned(
      left: 10, right: 10, top: _rowTop(f, i), height: 42,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(color: hl ? const Color(0xFF353837) : const Color(0xFF1B1C1C), borderRadius: BorderRadius.circular(12)),
        child: Row(children: [
          if (r.logo) ...[const Mascot(size: 24), const SizedBox(width: 8)],
          Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(r.text, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
            if (r.sub.isNotEmpty) Text(r.sub, style: const TextStyle(fontSize: 9.5, color: C.muted)),
          ])),
          if (r.toggle)
            Container(
              width: 38, height: 20,
              decoration: BoxDecoration(color: on ? C.green : const Color(0xFF555857), borderRadius: BorderRadius.circular(10)),
              child: AnimatedAlign(
                duration: const Duration(milliseconds: 200),
                alignment: on ? Alignment.centerRight : Alignment.centerLeft,
                child: Container(width: 16, height: 16, margin: const EdgeInsets.all(2), decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle)),
              ),
            ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_f.isEmpty) return const SizedBox.shrink();
    return AnimatedBuilder(
      animation: _c,
      builder: (_, __) {
        final n = _f.length;
        final v = _c.value * n;
        final fi = v.floor().clamp(0, n - 1);
        final p = v - fi;
        final f = _f[fi];
        final tapping = p > .5 && p < .72;
        final tgt = _target(f);
        final prev = fi == 0 ? const Offset(_gw / 2, _gh - 14) : (_target(_f[fi - 1]) ?? const Offset(_gw / 2, _gh / 2));
        final mv = Curves.easeInOut.transform((p / .42).clamp(0.0, 1.0));
        final pos = tgt == null ? null : Offset.lerp(prev, tgt, mv)!;
        final screen = Container(
          width: _gw, height: _gh, clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(color: const Color(0xFF101112), borderRadius: BorderRadius.circular(26)),
          foregroundDecoration: BoxDecoration(borderRadius: BorderRadius.circular(26), border: Border.all(color: const Color(0xFF2A2C2B), width: 5)),
          child: Stack(children: [
            Positioned(left: 12, top: 14, child: Row(children: [
              const Icon(Icons.arrow_back, size: 18, color: Colors.white),
              const SizedBox(width: 8),
              Text(f.header, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
            ])),
            if (f.dots)
              Positioned(right: 10, top: 12, child: Container(width: 26, height: 26, decoration: BoxDecoration(shape: BoxShape.circle, color: f.hit == GT.dots && tapping ? Colors.white24 : Colors.transparent), child: const Icon(Icons.more_vert, size: 20, color: Colors.white))),
            if (f.logoHeader)
              const Positioned(left: 0, right: 0, top: 44, child: Column(children: [
                Mascot(size: 54),
                SizedBox(height: 6),
                Text('Study Shield', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                Text('Version 1.0.2', style: TextStyle(fontSize: 10, color: C.muted)),
              ])),
            for (var i = 0; i < f.rows.length; i++) _row(f, i, f.rows[i], p, tapping),
            if (f.menu != null)
              Positioned(right: 10, top: 44, width: 160, height: 38, child: Container(
                alignment: Alignment.centerLeft, padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(color: f.hit == GT.menu && tapping ? const Color(0xFF454848) : const Color(0xFF2F3030), borderRadius: BorderRadius.circular(10), boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 14)]),
                child: Text(f.menu!, style: const TextStyle(fontSize: 11.5)),
              )),
            if (f.dialogTitle != null) ...[
              Positioned.fill(child: Container(color: Colors.black54)),
              Positioned(left: 18, right: 18, top: _gh / 2 - 55, height: 110, child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: const Color(0xFF2A2C2B), borderRadius: BorderRadius.circular(16)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(f.dialogTitle!, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                  const Spacer(),
                  Align(alignment: Alignment.centerRight, child: Container(
                    width: 64, height: 30, alignment: Alignment.center,
                    decoration: BoxDecoration(color: f.hit == GT.btn && tapping ? C.green : const Color(0xFF1F2A1F), borderRadius: BorderRadius.circular(15)),
                    child: Text(f.dialogBtn ?? 'OK', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: f.hit == GT.btn && tapping ? C.ink : C.green)),
                  )),
                ]),
              )),
            ],
            if (f.done != null)
              Positioned(left: 14, right: 14, bottom: 20, child: Container(
                padding: const EdgeInsets.symmetric(vertical: 9), alignment: Alignment.center,
                decoration: BoxDecoration(color: const Color(0xFF2A2C2B), borderRadius: BorderRadius.circular(18)),
                child: Text(f.done!, style: const TextStyle(fontSize: 11.5, color: Color(0xFFC9F5B3))),
              )),
            if (pos != null)
              Positioned(left: pos.dx - 18, top: pos.dy - 18, child: Transform.scale(
                scale: tapping ? .8 : 1.0,
                child: Container(width: 36, height: 36, decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: tapping ? .55 : .3), border: Border.all(color: Colors.white, width: 2))),
              )),
          ]),
        );
        return Column(mainAxisSize: MainAxisSize.min, children: [
          SizedBox(height: 250, child: FittedBox(child: screen)),
          const SizedBox(height: 8),
          Text(f.cap, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: C.green)),
        ]);
      },
    );
  }
}