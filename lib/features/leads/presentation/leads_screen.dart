import 'package:tripinstays_owner/app/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/api/api_service.dart';
import '../domain/lead.dart';
import 'package:go_router/go_router.dart';
import '../../experience/domain/experience.dart';
import '../../guests/domain/guest.dart';
import '../../phase2_providers.dart';
import 'leads_providers.dart';
import '../../../core/api/http_api.dart';

class LeadsScreen extends ConsumerWidget {
  const LeadsScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final guests = ref.watch(guestsProvider).valueOrNull ?? [];
    String? flag(Lead l) {
      final g = guests.where((g) => g.phone == normalizePhone(l.phone)).firstOrNull;
      return g == null ? null : repeatFlag(g.lifetimeStays, g.lastStay);
    }
    return ref.watch(leadsProvider).when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
        data: (leads) => ListView(children: [
          if (useRealApi)
            ListTile(leading: const Icon(Icons.alarm), title: const Text('Follow-ups due'), trailing: const Icon(Icons.chevron_right), onTap: () => context.push('/followups')),
          for (final l in leads)
            ListTile(
              title: Text(humanize(l.name)),
              subtitle: Text('${humanize(l.source.name)} · ${l.guests} guests${flag(l) == null ? '' : ' · ${flag(l)}'}'),
              onLongPress: () => context.push('/bookings/new?leadId=${l.id}'), // one-tap booking from lead
              trailing: DropdownButton<LeadStatus>(
                value: l.status,
                items: [for (final s in LeadStatus.values) DropdownMenuItem(value: s, child: Text(humanize(s.name)))],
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
}
