import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/api/api_service.dart';
import '../domain/lead.dart';
import 'package:go_router/go_router.dart';
import 'leads_providers.dart';

class LeadsScreen extends ConsumerWidget {
  const LeadsScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => ref.watch(leadsProvider).when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
        data: (leads) => ListView(children: [
          for (final l in leads)
            ListTile(
              title: Text(l.name),
              subtitle: Text('${l.source.name} · ${l.guests} guests'),
              onLongPress: () => context.push('/bookings/new?leadId=${l.id}'), // one-tap booking from lead
              trailing: DropdownButton<LeadStatus>(
                value: l.status,
                items: [for (final s in LeadStatus.values) DropdownMenuItem(value: s, child: Text(s.name))],
                onChanged: (s) async {
                  final api = ref.read(apiProvider);
                  final updated = await api.updateLeadStatus(l.id, s!);
                  // Phase 2: a confirmed lead creates or links a guest profile by phone.
                  if (s == LeadStatus.confirmed) await api.upsertGuestFromLead(updated);
                  ref.invalidate(leadsProvider);
                },
              ),
            ),
        ]),
      );
}
