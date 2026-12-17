import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/api/api_service.dart';
import 'wa_providers.dart';
import '../../../core/api/http_api.dart';
import '../../leads/presentation/followups.dart';
import '../../leads/presentation/leads_providers.dart';

class ChatScreen extends ConsumerStatefulWidget {
  final String conversationId;
  const ChatScreen({super.key, required this.conversationId});
  @override
  ConsumerState<ChatScreen> createState() => _S();
}

class _S extends ConsumerState<ChatScreen> {
  final ctrl = TextEditingController();
  @override
  Widget build(BuildContext context) {
    final all = ref.watch(conversationsProvider);
    final c = all.valueOrNull?.where((c) => c.id == widget.conversationId).firstOrNull;
    if (c == null) {
      return Scaffold(appBar: AppBar(), body: Center(child: all.isLoading ? const CircularProgressIndicator() : const Text('Conversation not found')));
    }
    final open = c.windowOpen(DateTime.now());
    return Scaffold(
      appBar: AppBar(title: Text(c.guestName), actions: [
        if (useRealApi)
          IconButton(
            tooltip: 'Save as lead and add follow-up',
            icon: const Icon(Icons.person_add_alt_1),
            onPressed: () async {
              final m = ScaffoldMessenger.of(context);
              try {
                final leadId = await FollowUps.saveChatAsLead(c.guestPhone);
                ref.invalidate(leadsProvider);
                if (!context.mounted) return;
                final added = await showFollowUpDialog(context, leadId);
                m.showSnackBar(SnackBar(content: Text(added ? 'Saved as lead with follow-up' : 'Saved as lead #$leadId')));
              } catch (e) {
                m.showSnackBar(SnackBar(content: Text('$e')));
              }
            },
          ),
      ]),
      body: Column(children: [
        MaterialBanner(
          content: Text(open ? '24-hour window open: free-form replies allowed' : 'Window closed: only approved templates can be sent'),
          leading: Icon(open ? Icons.lock_open : Icons.lock_clock),
          actions: const [SizedBox.shrink()],
        ),
        Expanded(
          child: ListView(children: [
            for (final m in c.messages)
              Align(
                alignment: m.outgoing ? Alignment.centerRight : Alignment.centerLeft,
                child: Card(child: Padding(padding: const EdgeInsets.all(10), child: Text(m.text))),
              ),
          ]),
        ),
        Row(children: [
          Expanded(child: TextField(controller: ctrl, enabled: open, decoration: const InputDecoration(hintText: 'Message', contentPadding: EdgeInsets.all(12)))),
          IconButton(
            icon: const Icon(Icons.send),
            onPressed: !open ? null : () async {
              await ref.read(apiProvider).sendText(c.id, ctrl.text);
              ctrl.clear();
              ref.invalidate(conversationsProvider);
            },
          ),
        ]),
      ]),
    );
  }
}
