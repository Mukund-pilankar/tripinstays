import '../../guide/guide_screen.dart';
import '../../leads/presentation/followups.dart';
import '../../../core/api/http_api.dart';
import 'package:intl/intl.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../leads/domain/lead.dart';
import '../../leads/presentation/leads_providers.dart';
import '../../leads/presentation/leads_screen.dart';
import '../../whatsapp/presentation/inbox_screen.dart';
import 'package:go_router/go_router.dart';
import '../../engagement/data/engagement_api.dart';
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
  void initState() {
    super.initState();
    guideSeen().then((seen) {
      if (!seen && mounted) context.push('/guide');
    });
  }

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
    final t = Theme.of(context);
    final leads = ref.watch(leadsProvider).valueOrNull ?? [];
    final bookings = ref.watch(bookingsProvider).valueOrNull ?? [];
    final now = DateTime.now();
    bool sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;
    final arrivals = bookings.where((b) => sameDay(b.checkIn, now) && b.blocksDates).length;
    final departures = bookings.where((b) => sameDay(b.checkOut, now) && b.blocksDates).length;
    final inHouse = bookings.where((b) => b.status == BookingStatus.checkedIn).length;
    final dues = bookings.where((b) => b.blocksDates && b.balance > 0).fold(0, (s, b) => s + b.balance);
    final upcoming = bookings.where((b) => b.blocksDates && !b.checkOut.isBefore(DateUtils.dateOnly(now))).toList()..sort((a, b) => a.checkIn.compareTo(b.checkIn));
    final uncontacted = leads.where((l) => l.status == LeadStatus.fresh).toList();
    final followDue = useRealApi
        ? (ref.watch(followUpsProvider).valueOrNull ?? const []).length
        : (ref.watch(followUpStatesProvider).valueOrNull ?? []).where((f) => f.stoppedBy == null).length;
    final score = useRealApi ? null : ref.watch(responseScoreProvider).valueOrNull;
    final inr = NumberFormat.decimalPattern('en_IN');

    Widget heroStat(String v, String k) => Expanded(
          child: Column(children: [
            Text(v, style: t.textTheme.headlineSmall?.copyWith(color: Brand.onNavy, fontWeight: FontWeight.w800)),
            Text(k, style: const TextStyle(color: Color(0xCCF8FBFE), fontSize: 12)),
          ]),
        );
    Widget tile(IconData icon, String value, String label, String? route) => BrandCard(
          onTap: route == null ? null : () => context.push(route),
          padding: const EdgeInsets.all(14),
          child: Row(children: [
            CircleAvatar(radius: 20, backgroundColor: Brand.tint, child: Icon(icon, color: Brand.navy, size: 20)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(value, style: t.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800))),
                Text(label, style: t.textTheme.labelMedium?.copyWith(color: Brand.muted), maxLines: 1, overflow: TextOverflow.ellipsis),
              ]),
            ),
          ]),
        );
    Widget action(IconData icon, String label, String route) => Expanded(
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => context.push(route),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(children: [
                Container(width: 48, height: 48, decoration: BoxDecoration(color: Brand.surface, borderRadius: BorderRadius.circular(14), boxShadow: Brand.shadow), child: Icon(icon, color: Brand.navy)),
                const SizedBox(height: 6),
                Text(label, style: t.textTheme.labelSmall, textAlign: TextAlign.center),
              ]),
            ),
          ),
        );

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(leadsProvider);
        ref.invalidate(bookingsProvider);
        if (useRealApi) ref.invalidate(followUpsProvider);
      },
      child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
        Container(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
          decoration: BoxDecoration(color: Brand.navy, borderRadius: BorderRadius.circular(Brand.radius)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Today · ${DateFormat('EEE, d MMM').format(now)}', style: t.textTheme.titleMedium?.copyWith(color: Brand.onNavy)),
            const SizedBox(height: 14),
            Row(children: [heroStat('$arrivals', 'Arrivals'), heroStat('$departures', 'Departures'), heroStat('$inHouse', 'In-house')]),
            const SizedBox(height: 12),
            InkWell(
              onTap: () => context.push('/dues'),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(color: const Color(0x22FFFFFF), borderRadius: BorderRadius.circular(12)),
                child: Text('Balance due from guests: ₹${inr.format(dues)}', style: const TextStyle(color: Brand.onNavy, fontWeight: FontWeight.w700)),
              ),
            ),
          ]),
        ),
        const SizedBox(height: 14),
        Row(children: [
          action(Icons.add_home_work_outlined, 'Record\nbooking', '/bookings/new'),
          action(Icons.calendar_month, 'Occupancy', '/occupancy'),
          action(Icons.alarm, 'Follow-ups', useRealApi ? '/followups' : '/engagement/follow-ups'),
          action(Icons.account_balance_wallet_outlined, 'Money', '/money'),
        ]),
        const SizedBox(height: 8),
        if (uncontacted.isNotEmpty)
          BrandCard(
            onTap: useRealApi ? () => context.push('/followups') : null,
            padding: const EdgeInsets.all(14),
            child: Row(children: [
              const Icon(Icons.priority_high, color: Colors.orange),
              const SizedBox(width: 10),
              Expanded(child: Text('${uncontacted.length} new ${uncontacted.length == 1 ? 'lead' : 'leads'} waiting for a reply: ${uncontacted.take(3).map((l) => l.name).join(', ')}',
                  style: t.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600))),
            ]),
          ),
        const SizedBox(height: 12),
        GridView.count(
          crossAxisCount: 2, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10, crossAxisSpacing: 10, childAspectRatio: 2.1,
          children: [
            tile(Icons.people_alt_outlined, '${uncontacted.length}', 'New leads', null),
            tile(Icons.alarm, '$followDue', 'Follow-ups due', useRealApi ? '/followups' : '/engagement/follow-ups'),
            tile(Icons.event_available, '${upcoming.length}', 'Upcoming stays', '/bookings'),
            tile(Icons.check_circle_outline, '${leads.where((l) => l.status == LeadStatus.confirmed).length}', 'Confirmed leads', null),
            if (score != null) tile(Icons.speed, '${score.score}/100', 'Response score', '/engagement/score'),
          ],
        ),
        if (upcoming.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text('Next stays', style: t.textTheme.titleMedium),
          const SizedBox(height: 6),
          for (final b in upcoming.take(4))
            ListTile(
              leading: CircleAvatar(backgroundColor: Brand.tint, child: Text(b.guestName.isEmpty ? '?' : b.guestName[0], style: const TextStyle(color: Brand.navy))),
              title: Text(b.guestName),
              subtitle: Text('${DateFormat('d MMM').format(b.checkIn)} – ${DateFormat('d MMM').format(b.checkOut)} · ${humanize(b.status.name)}'),
              trailing: b.balance > 0 ? Text('₹${inr.format(b.balance)} due', style: const TextStyle(color: Colors.orange, fontWeight: FontWeight.w700)) : null,
              onTap: () => context.push('/bookings/${b.id}'),
            ),
        ],
      ]),
    );
  }
}
