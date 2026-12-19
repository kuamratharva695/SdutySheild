import 'package:material_ui/material_ui.dart';
import 'theme/app_theme.dart';

String fmtDuration(int s) {
  final h = s ~/ 3600, m = (s % 3600) ~/ 60, x = s % 60;
  final p = <String>[if (h > 0) '${h}h', if (m > 0) '${m}m', if (x > 0 || (h == 0 && m == 0)) '${x}s'];
  return p.join(' ');
}

/// Custom time: hours + minutes + seconds. Minimum 10 seconds, maximum 12 hours. Returns total seconds.
Future<int?> showDurationPicker(BuildContext context, {int initialSec = 1800, int minSec = 10, int maxSec = 43200}) {
  final h = TextEditingController(text: '${initialSec ~/ 3600}');
  final m = TextEditingController(text: '${(initialSec % 3600) ~/ 60}');
  final s = TextEditingController(text: '${initialSec % 60}');
  const presets = <(String, int)>[('10s', 10), ('30s', 30), ('1m', 60), ('5m', 300), ('15m', 900), ('30m', 1800), ('45m', 2700), ('1h', 3600), ('2h', 7200), ('3h', 10800)];
  return showDialog<int>(context: context, builder: (d) => StatefulBuilder(builder: (ctx, set) {
        int total() => (int.tryParse(h.text) ?? 0) * 3600 + (int.tryParse(m.text) ?? 0) * 60 + (int.tryParse(s.text) ?? 0);
        final t = total();
        final err = t < minSec ? 'Minimum is 10 seconds' : (t > maxSec ? 'Maximum is 12 hours' : null);
        Widget field(TextEditingController c, String label) => Expanded(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: TextField(
              controller: c, keyboardType: TextInputType.number, textAlign: TextAlign.center, onChanged: (_) => set(() {}),
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
              decoration: InputDecoration(labelText: label, counterText: ''), maxLength: 3,
            )));
        return AlertDialog(
          backgroundColor: C.sheet,
          title: const Text('Study time'),
          content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
            Wrap(spacing: 8, runSpacing: 4, children: [
              for (final p in presets) ActionChip(label: Text(p.$1), onPressed: () { h.text = '${p.$2 ~/ 3600}'; m.text = '${(p.$2 % 3600) ~/ 60}'; s.text = '${p.$2 % 60}'; set(() {}); }),
            ]),
            const SizedBox(height: 14),
            Row(children: [field(h, 'Hours'), field(m, 'Minutes'), field(s, 'Seconds')]),
            const SizedBox(height: 10),
            Text(err ?? 'Total: ${fmtDuration(t)}', style: TextStyle(color: err == null ? C.green : C.danger, fontWeight: FontWeight.w600)),
          ])),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancel')),
            TextButton(onPressed: err == null ? () => Navigator.pop(d, t) : null, child: const Text('Set')),
          ],
        );
      }));
}
