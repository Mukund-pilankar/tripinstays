import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'wa_providers.dart';

/// Shared team inbox across all connected numbers.
class InboxScreen extends ConsumerWidget {
  const InboxScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => ref.watch(conversationsProvider).when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
        data: (cs) => ListView(children: [
          ListTile(leading: const Icon(Icons.settings_phone), title: const Text('WhatsApp numbers'), onTap: () => context.push('/whatsapp/numbers')),
          const Divider(),
          for (final c in cs)
            ListTile(
              title: Text(c.guestName),
              subtitle: Text(c.messages.isEmpty ? '' : c.messages.last.text, maxLines: 1),
              trailing: c.assignedTo == null ? const Text('Unassigned') : const Icon(Icons.person),
              onTap: () => context.push('/chat/${c.id}'),
            ),
        ]),
      );
}
