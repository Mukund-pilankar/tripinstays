import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../leads/domain/lead.dart';
import '../../leads/presentation/leads_providers.dart';
import '../../leads/presentation/leads_screen.dart';
import '../../whatsapp/presentation/inbox_screen.dart';
import 'package:go_router/go_router.dart';
import '../../engagement/data/engagement_api.dart';
import '../../engagement/domain/engagement.dart';
import '../../phase2_providers.dart';
import 'more_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});
  @override
  State<HomeShell> createState() => _S();
}

class _S extends State<HomeShell> {
  int i = 0;
  static const titles = ['Dashboard', 'Leads', 'Inbox', 'More'];
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(titles[i])),
        body: [const DashboardScreen(), const LeadsScreen(), const InboxScreen(), const MoreScreen()][i],
        bottomNavigationBar: NavigationBar(
          selectedIndex: i,
          onDestinationSelected: (v) => setState(() => i = v),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.dashboard), label: 'Home'),
            NavigationDestination(icon: Icon(Icons.people), label: 'Leads'),
            NavigationDestination(icon: Icon(Icons.chat), label: 'Inbox'),
            NavigationDestination(icon: Icon(Icons.menu), label: 'More'),
          ],
        ),
      );
}

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final leads = ref.watch(leadsProvider).valueOrNull ?? [];
    final score = ref.watch(responseScoreProvider).valueOrNull;
    final follow = ref.watch(followUpStatesProvider).valueOrNull ?? [];
    final guests = ref.watch(guestsProvider).valueOrNull ?? [];
    final campaigns = ref.watch(campaignsProvider).valueOrNull ?? [];
    final wallet = ref.watch(walletProvider).valueOrNull;
    final now = DateTime.now();
    final uncontacted = leads.where((l) => l.status == LeadStatus.fresh).toList();
    final occasions = guests.where((g) => g.birthday?.month == now.month || g.anniversary?.month == now.month).length;
    final lastSent = campaigns.where((c) => c.status == CampaignStatus.sent).lastOrNull;
    Widget tile(String label, Object v, [String? route]) =>
        Card(child: ListTile(title: Text('$v'), subtitle: Text(label), onTap: route == null ? null : () => context.push(route)));
    return ListView(padding: const EdgeInsets.all(12), children: [
      if (uncontacted.isNotEmpty)
        MaterialBanner(
          content: Text('${uncontacted.length} uncontacted leads: ${uncontacted.map((l) => l.name).join(', ')}'),
          leading: const Icon(Icons.warning_amber),
          actions: [
            TextButton(onPressed: () {}, child: const Text('Call')),
            TextButton(onPressed: () {}, child: const Text('WhatsApp')),
          ],
        ),
      if (score != null) tile('Response score', '${score.score}/100', '/engagement/score'),
      tile('Follow-ups running', follow.where((f) => f.stoppedBy == null).length, '/engagement/follow-ups'),
      tile('Birthdays and anniversaries this month', occasions, '/crm'),
      if (lastSent != null) tile('Last campaign: ${lastSent.name}', '${lastSent.leads} leads, ${lastSent.bookingsRecorded} bookings', '/campaigns'),
      if (wallet != null) tile('Message credits', wallet.balance, '/credits'),
      tile('New leads', uncontacted.length),
      tile('Follow-ups due', leads.where((l) => l.status == LeadStatus.followUp).length),
      tile('Confirmed', leads.where((l) => l.status == LeadStatus.confirmed).length),
    ]);
  }
}
