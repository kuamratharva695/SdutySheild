import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../core/providers.dart';
import '../core/widgets.dart';

const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

class ScheduleScreen extends ConsumerStatefulWidget {
  const ScheduleScreen({super.key});
  @override
  ConsumerState<ScheduleScreen> createState() => _Sc();
}

class _Sc extends ConsumerState<ScheduleScreen> {
  int _sel = DateTime.now().weekday; // 1..7

  Future<void> _add(List<Map<String, dynamic>> existing) async {
    final bl = await ref.read(blocklistProvider.future);
    final blocked = (bl['apps'] as List).map((a) => Map<String, dynamic>.from(a)).toList();
    int day = _sel;
    TimeOfDay st = const TimeOfDay(hour: 18, minute: 0), en = const TimeOfDay(hour: 20, minute: 0);
    String repeat = 'weekly';
    final apps = <String>{...blocked.map((a) => a['packageName'] as String)};
    String f(TimeOfDay t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
    if (!mounted) return;
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => Padding(
          padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(c).viewInsets.bottom + 16),
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('New schedule', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              DropdownButtonFormField<int>(value: day, decoration: const InputDecoration(labelText: 'Day'), items: [for (var i = 1; i <= 7; i++) DropdownMenuItem(value: i, child: Text(_days[i - 1]))], onChanged: (v) => set(() => day = v!)),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(child: OutlinedButton(onPressed: () async { final t = await showTimePicker(context: c, initialTime: st); if (t != null) set(() => st = t); }, child: Text('Start ${f(st)}'))),
                const SizedBox(width: 8),
                Expanded(child: OutlinedButton(onPressed: () async { final t = await showTimePicker(context: c, initialTime: en); if (t != null) set(() => en = t); }, child: Text('End ${f(en)}'))),
              ]),
              const SizedBox(height: 12),
              SegmentedButton<String>(segments: const [ButtonSegment(value: 'weekly', label: Text('Weekly')), ButtonSegment(value: 'daily', label: Text('Daily'))], selected: {repeat}, onSelectionChanged: (s) => set(() => repeat = s.first)),
              const SizedBox(height: 12),
              const Text('Apps to block in this schedule', style: TextStyle(fontWeight: FontWeight.bold)),
              if (blocked.isEmpty) const Padding(padding: EdgeInsets.all(8), child: Text('Add apps in App Blocker first.')),
              for (final a in blocked)
                CheckboxListTile(dense: true, title: Text('${a['name'] ?? a['packageName']}'), value: apps.contains(a['packageName']), onChanged: (v) => set(() => v == true ? apps.add(a['packageName']) : apps.remove(a['packageName']))),
              const SizedBox(height: 8),
              FilledButton(
                onPressed: () {
                  if (en.hour * 60 + en.minute <= st.hour * 60 + st.minute) return toast(c, 'End time must be after start time');
                  if (apps.isEmpty) return toast(c, 'Select at least one app');
                  Navigator.pop(c, true);
                },
                child: const Text('Save schedule'),
              ),
            ]),
          ),
        ),
      ),
    );
    if (ok != true || !mounted) return;
    await guard(context, () async {
      await ref.read(repoProvider).createSchedule({'day': day, 'startTime': f(st), 'endTime': f(en), 'repeat': repeat, 'blockedApps': apps.toList()});
      ref.invalidate(schedulesProvider);
    });
  }

  @override
  Widget build(BuildContext context) {
    final sch = ref.watch(schedulesProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Schedule Planner')),
      floatingActionButton: FloatingActionButton.extended(onPressed: () => _add(sch.valueOrNull ?? []), icon: const Icon(Icons.add), label: const Text('Add')),
      body: AsyncView(
        value: sch,
        onRetry: () => ref.invalidate(schedulesProvider),
        builder: (list) {
          bool hits(Map s, int d) => s['repeat'] == 'daily' || (s['day'] as num).toInt() == d;
          final today = list.where((s) => hits(s, _sel)).toList()..sort((a, b) => '${a['startTime']}'.compareTo('${b['startTime']}'));
          return ListView(padding: const EdgeInsets.all(16), children: [
            Row(children: [
              for (var d = 1; d <= 7; d++)
                Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _sel = d),
                    child: Container(
                      margin: const EdgeInsets.all(2),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(color: _sel == d ? Theme.of(context).colorScheme.primary : Theme.of(context).cardColor, borderRadius: BorderRadius.circular(12)),
                      child: Column(children: [Text(_days[d - 1], style: const TextStyle(fontSize: 12)), const SizedBox(height: 6), Text('${list.where((s) => hits(s, d)).length}', style: const TextStyle(fontWeight: FontWeight.bold))]),
                    ),
                  ),
                ),
            ]),
            const SizedBox(height: 16),
            Text(_days[_sel - 1], style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            if (today.isEmpty) const Padding(padding: EdgeInsets.all(24), child: Center(child: Text('No schedules for this day'))),
            for (final s in today)
              Panel(
                child: Row(children: [
                  const Icon(Icons.schedule),
                  const SizedBox(width: 12),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('${s['startTime']} - ${s['endTime']}', style: const TextStyle(fontWeight: FontWeight.bold)), Text('${s['repeat']}  •  ${(s['blockedApps'] as List).length} apps', style: const TextStyle(fontSize: 12, color: Colors.white60))])),
                  IconButton(icon: const Icon(Icons.delete_outline, color: Colors.redAccent), onPressed: () => guard(context, () async { await ref.read(repoProvider).deleteSchedule('${s['id']}'); ref.invalidate(schedulesProvider); })),
                ]),
              ),
          ]);
        },
      ),
    );
  }
}
