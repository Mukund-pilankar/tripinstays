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
import '../../stays/data/stays_api.dart';
import '../../stays/domain/stays.dart';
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
    final bookings = ref.watch(bookingsProvider).valueOrNull ?? [];
    bool sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;
    final arrivals = bookings.where((b) => sameDay(b.checkIn, now) && b.status == BookingStatus.confirmed).length;
    final departures = bookings.where((b) => sameDay(b.checkOut, now) && b.status == BookingStatus.checkedIn).length;
    final inHouse = bookings.where((b) => b.status == BookingStatus.checkedIn).length;
    final dues = bookings.where((b) => b.blocksDates && b.balance > 0 && b.checkIn.difference(now).inDays <= 7).fold(0, (s, b) => s + b.balance);
    final formCPending = bookings.where((b) => b.status == BookingStatus.checkedIn).where((b) => ref.watch(guestFormProvider(b.id)).valueOrNull?.formCPending ?? false).length;
    final formsPending = bookings.where((b) => b.status == BookingStatus.confirmed).where((b) => !(ref.watch(guestFormProvider(b.id)).valueOrNull?.submitted ?? true)).length;
    return ListView(padding: const EdgeInsets.all(12), children: [
      Card(
        child: ListTile(
          title: const Text('Today'),
          subtitle: Text('Arrivals $arrivals · departures $departures · in-house $inHouse\n'
              'Guest forms pending $formsPending · Form C pending $formCPending\n'
              'Dues this week ₹$dues · occupancy ${(occupancy(bookings, now, 2) * 100).round()}% this month'),
          onTap: () => context.push('/bookings'),
        ),
      ),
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
