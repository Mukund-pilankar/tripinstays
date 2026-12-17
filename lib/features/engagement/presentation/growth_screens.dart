import 'package:tripinstays_owner/app/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/widgets/async_list.dart';
import '../../../core/widgets/locked_feature.dart';
import '../../credits/presentation/credits_screen.dart';
import '../../credits/domain/credits.dart';
import '../../guests/domain/guest.dart';
import '../../phase2_providers.dart';
import '../data/engagement_api.dart';
import '../domain/engagement.dart';
import 'gates.dart';

/// 5. Past-guest CRM with segments and guest detail.
class GuestCrmScreen extends ConsumerStatefulWidget {
  const GuestCrmScreen({super.key});
  @override
  ConsumerState<GuestCrmScreen> createState() => _CrmState();
}

class _CrmState extends ConsumerState<GuestCrmScreen> {
  String q = '';
  Segment? seg;
  @override
  Widget build(BuildContext context) {
    final guests = ref.watch(guestsProvider).valueOrNull ?? [];
    final segs = ref.watch(segmentsProvider).valueOrNull ?? [];
    final now = DateTime.now();
    final shown = guests.where((g) => (q.isEmpty || '${humanize(g.name)} ${g.phone} ${g.city}'.toLowerCase().contains(q)) && (seg == null || seg!.matches(g, now))).toList();
    return LockedFeature(
      requirement: growGate,
      child: Scaffold(
        appBar: AppBar(title: const Text('Past guests'), actions: [
          IconButton(icon: const Icon(Icons.upload_file), tooltip: 'Import CSV or contacts', onPressed: () => ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Import from CSV or phone contacts (asks permission); imported guests start opted out.')))),
        ]),
        body: ListView(children: [
          Padding(padding: const EdgeInsets.all(8), child: TextField(decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search guests'), onChanged: (v) => setState(() => q = v.toLowerCase()))),
          Wrap(spacing: 6, children: [
            for (final s in segs) ChoiceChip(label: Text(humanize(s.name)), selected: seg?.id == s.id, onSelected: (v) => setState(() => seg = v ? s : null)),
          ]),
          for (final g in shown)
            ListTile(
              title: Text(humanize(g.name)),
              subtitle: Text('${g.city ?? '-'} · ${g.lifetimeStays} stays · ₹${g.lifetimeValueInr} recorded${g.marketingOptIn ? ' · opted in' : ''}'),
              onTap: () => showModalBottomSheet(context: context, builder: (_) => _GuestDetail(g)),
            ),
        ]),
      ),
    );
  }
}

class _GuestDetail extends StatelessWidget {
  final Guest g;
  const _GuestDetail(this.g);
  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(16), children: [
        Text(g.name, style: Theme.of(context).textTheme.titleLarge),
        Text('${g.phone} · ${g.email ?? 'no email'} · ${g.city ?? ''}'),
        Text('Tags: ${g.tags.join(', ')}'),
        Text('Stays: ${g.lifetimeStays} · Recorded spend: ₹${g.lifetimeValueInr}'),
        Text('Last stay: ${g.lastStay == null ? '-' : DateFormat.yMMMd().format(g.lastStay!)}'),
        Text('Marketing opt-in: ${g.marketingOptIn ? 'yes (${g.optInSource})' : 'no'}'),
        if (g.notes != null) Text('Notes: ${g.notes}'),
      ]);
}

/// 6 + 7. Occasion messages, festival calendar and campaigns.
class CampaignsScreen extends ConsumerWidget {
  const CampaignsScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fests = ref.watch(festivalsProvider).valueOrNull ?? [];
    return LockedFeature(
      requirement: growGate,
      child: AsyncScreen<List<Campaign>>(
        title: 'Campaigns',
        provider: campaignsProvider,
        fab: FloatingActionButton.extended(icon: const Icon(Icons.campaign), label: const Text('New campaign'), onPressed: () => _newCampaign(context, ref)),
        builder: (context, ref, cs) => ListView(children: [
          const ListTile(title: Text('Occasion messages'), subtitle: Text('Birthday, anniversary and "1 year since your stay" go out automatically with an optional offer code.')),
          ExpansionTile(title: const Text('Festival calendar'), children: [
            for (final f in fests)
              ListTile(title: Text(humanize(f.name)), subtitle: Text('${DateFormat.yMMMd().format(f.date)} · suggested send ${DateFormat.MMMd().format(f.suggestedSend)}')),
          ]),
          for (final c in cs)
            ListTile(
              title: Text(humanize(c.name)),
              subtitle: Text(c.status == CampaignStatus.sent
                  ? 'Sent ${c.sent} · delivered ${c.delivered} · read ${c.read} · replied ${c.replied} · ${c.leads} leads · ${c.bookingsRecorded} bookings recorded'
                  : '${humanize(c.status.name)} · ${DateFormat.MMMd().format(c.scheduledAt)}'),
            ),
        ]),
      ),
    );
  }

  Future<void> _newCampaign(BuildContext context, WidgetRef ref) async {
    final segs = await ref.read(segmentsProvider.future);
    final guests = await ref.read(guestsProvider.future);
    final wallet = await ref.read(walletProvider.future);
    final seg = segs.first;
    final audience = campaignAudience(guests, seg, DateTime.now());
    final est = const CreditPricing().estimate(recipients: audience.length, marketing: true);
    if (!context.mounted || !await confirmBulkSend(context, wallet, est)) return;
    await ref.read(engagementApiProvider).scheduleCampaign(Campaign(id: 'cp${DateTime.now().millisecondsSinceEpoch}', name: 'Christmas offer',
        segmentId: seg.id, templateName: 'festival_offer', creative: 'christmas', scheduledAt: DateTime.now().add(const Duration(days: 1)), status: CampaignStatus.scheduled));
    ref.invalidate(campaignsProvider);
  }
}

/// 8. Referrals. Rewards are given by the owner; no money moves through the app.
class ReferralsScreen extends StatelessWidget {
  const ReferralsScreen({super.key});
  @override
  Widget build(BuildContext context) => LockedFeature(
        requirement: growGate,
        child: AsyncScreen<List<Referral>>(
          title: 'Referrals',
          provider: referralsProvider,
          builder: (context, ref, rs) => ListView(children: [
            for (final r in rs)
              ListTile(
                title: Text('${r.guestName} · ${r.code}'),
                subtitle: Text('tripinstays.com/ref/${r.code} · ${r.leads} leads · reward: ${r.reward}'),
                trailing: r.rewardGiven
                    ? const Chip(label: Text('Given'))
                    : TextButton(
                        child: const Text('Mark given'),
                        onPressed: () async {
                          await ref.read(engagementApiProvider).markRewardGiven(r.code);
                          ref.invalidate(referralsProvider);
                        }),
              ),
          ]),
        ),
      );
}

/// 9. Managed services.
class ManagedScreen extends ConsumerWidget {
  const ManagedScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final campaigns = ref.watch(campaignsProvider).valueOrNull ?? [];
    final ctrl = TextEditingController();
    return LockedFeature(
      requirement: managedGate,
      child: AsyncScreen<List<AgentCall>>(
        title: 'Managed by TripInStays',
        provider: agentCallsProvider,
        builder: (context, ref, calls) => ListView(children: [
          ListTile(leading: const Icon(Icons.picture_as_pdf), title: const Text('Monthly report'), onTap: () => ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Report PDF is generated by the server (step 2.4).')))),
          const ListTile(title: Text('Lead calls')),
          for (final c in calls) ListTile(title: Text('${c.leadName} · ${humanize(c.outcome.name)}'), subtitle: Text(c.notes)),
          const ListTile(title: Text('Campaigns waiting for your approval')),
          for (final c in campaigns.where((c) => c.status == CampaignStatus.awaitingApproval))
            ListTile(
              title: Text(humanize(c.name)),
              trailing: FilledButton(
                  child: const Text('Approve'),
                  onPressed: () async {
                    await ref.read(engagementApiProvider).approveCampaign(c.id);
                    ref.invalidate(campaignsProvider);
                  }),
            ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              controller: ctrl,
              decoration: InputDecoration(
                hintText: 'Instructions for the team',
                suffixIcon: IconButton(icon: const Icon(Icons.send), onPressed: () => ref.read(engagementApiProvider).sendAgentInstruction(ctrl.text)),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}
