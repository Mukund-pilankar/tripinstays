import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../data/ops_api.dart';
import '../domain/ops.dart';

/// Housekeeping, maintenance and staff tasks with checklists.
class OpsScreen extends ConsumerWidget {
  const OpsScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tasks = ref.watch(tasksProvider).valueOrNull ?? [];
    final now = DateTime.now();
    Future<void> save(OpsTask t) async {
      await ref.read(opsApiProvider).save(t);
      ref.invalidate(tasksProvider);
    }
    return DefaultTabController(
      length: TaskKind.values.length,
      child: Scaffold(
        appBar: AppBar(title: const Text('Operations'), bottom: TabBar(tabs: [for (final k in TaskKind.values) Tab(text: k.name)])),
        floatingActionButton: FloatingActionButton.extended(
          icon: const Icon(Icons.add_task),
          label: const Text('Task'),
          onPressed: () async {
            final c = TextEditingController();
            final ok = await showDialog<bool>(context: context, builder: (d) => AlertDialog(
                  title: const Text('New task'),
                  content: TextField(controller: c, decoration: const InputDecoration(labelText: 'What needs doing?')),
                  actions: [FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Add'))],
                ));
            if (ok == true && c.text.isNotEmpty) {
              await save(OpsTask(id: 't${now.millisecondsSinceEpoch}', title: c.text, propertyId: 'p1', kind: TaskKind.staff, due: now.add(const Duration(days: 1))));
            }
          },
        ),
        body: TabBarView(children: [
          for (final k in TaskKind.values)
            ListView(children: [
              for (final t in tasks.where((t) => t.kind == k))
                ExpansionTile(
                  leading: Icon(t.status == TaskStatus.done ? Icons.check_circle : t.isOverdue(now) ? Icons.warning_amber : Icons.radio_button_unchecked,
                      color: t.isOverdue(now) ? Colors.red : null),
                  title: Text('${t.title}${t.priority == Priority.urgent ? ' · urgent' : ''}'),
                  subtitle: Text('${t.propertyId} · ${t.assignee ?? 'unassigned'} · due ${DateFormat('d MMM, h:mm a').format(t.due)}'
                      '${t.costInr == null ? '' : ' · ₹${t.costInr}'}'),
                  children: [
                    LinearProgressIndicator(value: t.progress),
                    for (var i = 0; i < t.checklist.length; i++)
                      CheckboxListTile(dense: true, value: t.checklist[i].done, title: Text(t.checklist[i].label), onChanged: (_) => save(t.toggle(i))),
                    if (t.checklist.isEmpty && t.status != TaskStatus.done)
                      TextButton(onPressed: () => save(t.copyWith(status: TaskStatus.done)), child: const Text('Mark done')),
                  ],
                ),
            ]),
        ]),
      ),
    );
  }
}
