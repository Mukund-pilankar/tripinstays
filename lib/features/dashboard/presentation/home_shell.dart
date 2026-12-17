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
import '../../../app/theme.dart';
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
        appBar: AppBar(title: i == 0 ? const BrandMark() : Text(titles[i])),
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
    Widget tile(String label, Object v, [String? route]) => BrandCard(
          onTap: route == null ? null : () => context.push(route),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text('$v', style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 4),
            Text(label, style: Theme.of(context).textTheme.bodySmall, maxLines: 2),
          ]),
        );
    final bookings = ref.watch(bookingsProvider).valueOrNull ?? [];
    bool sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;
    final arrivals = bookings.where((b) => sameDay(b.checkIn, now) && b.status == BookingStatus.confirmed).length;
    final departures = bookings.where((b) => sameDay(b.checkOut, now) && b.status == BookingStatus.checkedIn).length;
    final inHouse = bookings.where((b) => b.status == BookingStatus.checkedIn).length;
    final dues = bookings.where((b) => b.blocksDates && b.balance > 0 && b.checkIn.difference(now).inDays <= 7).fold(0, (s, b) => s + b.balance);
    final formCPending = bookings.where((b) => b.status == BookingStatus.checkedIn).where((b) => ref.watch(guestFormProvider(b.id)).valueOrNull?.formCPending ?? false).length;
    final formsPending = bookings.where((b) => b.status == BookingStatus.confirmed).where((b) => !(ref.watch(guestFormProvider(b.id)).valueOrNull?.submitted ?? true)).length;
    return ListView(padding: const EdgeInsets.all(12), children: [
      Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(color: Brand.navy, borderRadius: BorderRadius.circular(Brand.radius)),
        child: InkWell(
          onTap: () => context.push('/bookings'),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Today', style: Theme.of(context).textTheme.titleLarge?.copyWith(color: Brand.onNavy)),
            const SizedBox(height: 8),
            Text('Arrivals $arrivals · departures $departures · in-house $inHouse\n'
              'Guest forms pending $formsPending · Form C pending $formCPending\n'
              'Dues this week ₹$dues · occupancy ${(occupancy(bookings, now, 2) * 100).round()}% this month',
                style: const TextStyle(color: Brand.onNavy, height: 1.5)),
          ]),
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
      GridView.count(
        crossAxisCount: 2, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 4, crossAxisSpacing: 10, childAspectRatio: 1.45,
        children: [
          if (score != null) tile('Response score', '${score.score}/100', '/engagement/score'),
          tile('Follow-ups running', follow.where((f) => f.stoppedBy == null).length, '/engagement/follow-ups'),
          tile('Birthdays and anniversaries this month', occasions, '/crm'),
          if (lastSent != null) tile('Last campaign: ${humanize(lastSent.name)}', '${lastSent.leads} leads, ${lastSent.bookingsRecorded} bookings', '/campaigns'),
          if (wallet != null) tile('Message credits', wallet.balance, '/credits'),
          tile('New leads', uncontacted.length),
          tile('Follow-ups due', leads.where((l) => l.status == LeadStatus.followUp).length),
          tile('Confirmed', leads.where((l) => l.status == LeadStatus.confirmed).length),
        ],
      ),
    ]);
  }
}
