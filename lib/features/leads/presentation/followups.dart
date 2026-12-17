import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/api/http_api.dart';

/// WhatsApp chat -> lead -> follow-ups, against the live owner API.
class FollowUps {
  static Future<String> saveChatAsLead(String guestPhone) async =>
      '${(await Http.call('POST', '/wa/conversations/$guestPhone/lead', {}))['leadId']}';
  static Future<List<Map<String, dynamic>>> due() async => [for (final f in await Http.call('GET', '/followups') as List) Map<String, dynamic>.from(f)];
  static Future<void> add(String leadId, DateTime due, String note, String autoText) => Http.call('POST', '/leads/$leadId/followups',
      {'dueAt': due.toIso8601String().substring(0, 16).replaceFirst('T', ' '), 'note': note, 'autoText': autoText});
  static Future<void> done(String id) => Http.call('PATCH', '/followups/$id', {'status': 'done'});
}

final followUpsProvider = FutureProvider.autoDispose((_) => FollowUps.due());

/// Asks for date, note and optional auto message, then saves the follow-up.
Future<bool> showFollowUpDialog(BuildContext context, String leadId) async {
  var due = DateTime.now().add(const Duration(days: 1));
  final note = TextEditingController(), auto = TextEditingController();
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, set) => AlertDialog(
        title: const Text('Add follow-up'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('${due.day}/${due.month}/${due.year} ${due.hour.toString().padLeft(2, '0')}:${due.minute.toString().padLeft(2, '0')}'),
            trailing: const Icon(Icons.edit_calendar),
            onTap: () async {
              final d = await showDatePicker(context: c, firstDate: DateTime.now(), lastDate: DateTime.now().add(const Duration(days: 365)), initialDate: due);
              if (d == null || !c.mounted) return;
              final t = await showTimePicker(context: c, initialTime: TimeOfDay.fromDateTime(due));
              set(() => due = DateTime(d.year, d.month, d.day, t?.hour ?? 10, t?.minute ?? 0));
            },
          ),
          TextField(controller: note, decoration: const InputDecoration(labelText: 'Note, e.g. call back')),
          TextField(controller: auto, decoration: const InputDecoration(labelText: 'Auto WhatsApp message (optional)', helperText: 'Sent automatically if within 24h of the guest\'s last message')),
        ]),
        actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Save'))],
      ),
    ),
  );
  if (ok != true) return false;
  await FollowUps.add(leadId, due, note.text, auto.text);
  return true;
}

class FollowUpsScreen extends ConsumerWidget {
  const FollowUpsScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        appBar: AppBar(title: const Text('Follow-ups')),
        body: ref.watch(followUpsProvider).when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('$e')),
              data: (fs) => fs.isEmpty
                  ? const Center(child: Text('Nothing due. Add follow-ups from a WhatsApp chat.'))
                  : RefreshIndicator(
                      onRefresh: () => ref.refresh(followUpsProvider.future),
                      child: ListView(children: [
                        for (final f in fs)
                          ListTile(
                            leading: Icon(f['status'] == 'manual' ? Icons.warning_amber : Icons.alarm, color: f['status'] == 'manual' ? Colors.orange : null),
                            title: Text('${f['guest_name']} · ${'${f['due_at']}'.substring(0, 16)}'),
                            subtitle: Text([f['note'] ?? '', if (f['status'] == 'manual') 'Follow up yourself: 24h window closed'].where((s) => '$s'.isNotEmpty).join('\n')),
                            onTap: () => context.push('/chat/91${'${f['guest_mobile']}'.substring('${f['guest_mobile']}'.length - 10)}'),
                            trailing: TextButton(
                                onPressed: () async {
                                  await FollowUps.done('${f['id']}');
                                  ref.invalidate(followUpsProvider);
                                },
                                child: const Text('Done')),
                          ),
                      ]),
                    ),
            ),
      );
}
