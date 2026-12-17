import 'package:tripinstays_owner/app/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/widgets/async_list.dart';
import '../../../core/api/http_api.dart';
import '../data/stays_api.dart';
import '../domain/stays.dart';
import 'bookings_screens.dart';

/// 2. Occupancy calendar: one property at a time, month grid, booked days marked by status.
final ownerPropertiesProvider = FutureProvider<Map<String, String>>((ref) async {
  if (!useRealApi) return const {'p1': 'Lonavala Villa', 'p2': 'Alibaug Cottage'};
  return {for (final p in await Http.call('GET', '/properties') as List) '${p['id']}': '${p['name']}'};
});

class OccupancyCalendarScreen extends ConsumerStatefulWidget {
  const OccupancyCalendarScreen({super.key});
  @override
  ConsumerState<OccupancyCalendarScreen> createState() => _Cal();
}

class _Cal extends ConsumerState<OccupancyCalendarScreen> {
  DateTime month = DateTime(DateTime.now().year, DateTime.now().month);
  String? prop;

  @override
  Widget build(BuildContext context) {
    final props = ref.watch(ownerPropertiesProvider).valueOrNull ?? const {};
    return AsyncScreen<List<Booking>>(
      title: 'Occupancy',
      provider: bookingsProvider,
      fab: FloatingActionButton.extended(onPressed: () => context.push('/bookings/new'), icon: const Icon(Icons.add), label: const Text('Booking')),
      builder: (context, ref, all) {
        final pid = prop ?? (props.isNotEmpty ? props.keys.first : (all.isNotEmpty ? all.first.propertyId : ''));
        final bs = all.where((b) => b.propertyId == pid && b.blocksDates).toList();
        final days = DateTime(month.year, month.month + 1).difference(month).inDays;
        final lead = month.weekday - 1;
        Booking? at(DateTime d) => bs.where((b) => !d.isBefore(b.checkIn) && d.isBefore(b.checkOut)).firstOrNull;
        final booked = [for (var i = 1; i <= days; i++) DateTime(month.year, month.month, i)].where((d) => at(d) != null).length;
        final revenue = bs.where((b) => b.checkIn.year == month.year && b.checkIn.month == month.month).fold(0, (s, b) => s + b.total);
        final today = DateUtils.dateOnly(DateTime.now());
        final t = Theme.of(context);
        return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 96), children: [
          if (props.length > 1)
            SizedBox(
              height: 44,
              child: ListView(scrollDirection: Axis.horizontal, children: [
                for (final p in props.entries)
                  Padding(padding: const EdgeInsets.only(right: 8), child: ChoiceChip(label: Text(p.value), selected: p.key == pid, onSelected: (_) => setState(() => prop = p.key))),
              ]),
            ),
          const SizedBox(height: 8),
          Row(children: [
            _stat(t, '${days == 0 ? 0 : (booked * 100 / days).round()}%', 'Occupancy'),
            const SizedBox(width: 10),
            _stat(t, '$booked / $days', 'Nights booked'),
            const SizedBox(width: 10),
            _stat(t, '₹${NumberFormat.compact(locale: 'en_IN').format(revenue)}', 'Recorded'),
          ]),
          const SizedBox(height: 14),
          BrandCard(
            child: Column(children: [
              Row(children: [
                IconButton(icon: const Icon(Icons.chevron_left), onPressed: () => setState(() => month = DateTime(month.year, month.month - 1))),
                Expanded(child: Text(DateFormat.yMMMM().format(month), textAlign: TextAlign.center, style: t.textTheme.titleMedium)),
                IconButton(icon: const Icon(Icons.chevron_right), onPressed: () => setState(() => month = DateTime(month.year, month.month + 1))),
              ]),
              const SizedBox(height: 6),
              Row(children: [
                for (final w in const ['M', 'T', 'W', 'T', 'F', 'S', 'S'])
                  Expanded(child: Center(child: Text(w, style: t.textTheme.labelMedium?.copyWith(color: Brand.muted)))),
              ]),
              const SizedBox(height: 6),
              GridView.count(
                crossAxisCount: 7, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), mainAxisSpacing: 4, crossAxisSpacing: 4, childAspectRatio: .9,
                children: [
                  for (var i = 0; i < lead; i++) const SizedBox(),
                  for (var i = 1; i <= days; i++)
                    () {
                      final d = DateTime(month.year, month.month, i);
                      final b = at(d);
                      final c = b == null ? null : statusColor(b.status);
                      final start = b != null && DateUtils.isSameDay(b.checkIn, d);
                      return InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () => context.push(b == null ? '/bookings/new' : '/bookings/${b.id}'),
                        child: Container(
                          decoration: BoxDecoration(
                            color: c == null ? Brand.bg : c.withValues(alpha: .18),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: DateUtils.isSameDay(d, today) ? Brand.navy : (c ?? Colors.transparent), width: DateUtils.isSameDay(d, today) ? 1.6 : 1),
                          ),
                          padding: const EdgeInsets.all(3),
                          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                            Text('$i', style: TextStyle(fontWeight: FontWeight.w700, color: d.isBefore(today) ? Brand.muted : Brand.navy)),
                            if (b != null)
                              Text(start ? b.guestName.split(' ').first : '•', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 9.5, color: c, fontWeight: FontWeight.w700)),
                          ]),
                        ),
                      );
                    }(),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(spacing: 14, runSpacing: 6, children: [
                for (final s in const [BookingStatus.tentative, BookingStatus.confirmed, BookingStatus.checkedIn, BookingStatus.checkedOut])
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    Container(width: 10, height: 10, decoration: BoxDecoration(color: statusColor(s), shape: BoxShape.circle)),
                    const SizedBox(width: 5),
                    Text(humanize(s.name), style: t.textTheme.labelSmall),
                  ]),
                Row(mainAxisSize: MainAxisSize.min, children: [
                  Container(width: 10, height: 10, decoration: BoxDecoration(color: Brand.bg, border: Border.all(color: Brand.line), shape: BoxShape.circle)),
                  const SizedBox(width: 5),
                  Text('Free', style: t.textTheme.labelSmall),
                ]),
              ]),
            ]),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            icon: const Icon(Icons.share),
            label: const Text('Share free dates on WhatsApp'),
            onPressed: () {
              final free = [for (var i = 1; i <= days; i++) DateTime(month.year, month.month, i)].where((d) => !d.isBefore(today) && at(d) == null);
              Clipboard.setData(ClipboardData(text: '${props[pid] ?? 'Our property'} is free on: ${free.map(DateFormat('d MMM').format).join(', ')}'));
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Free dates copied. Paste in WhatsApp.')));
            },
          ),
        ]);
      },
    );
  }

  Widget _stat(ThemeData t, String v, String k) => Expanded(
        child: BrandCard(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(v, style: t.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800), maxLines: 1, overflow: TextOverflow.ellipsis),
            Text(k, style: t.textTheme.labelSmall?.copyWith(color: Brand.muted)),
          ]),
        ),
      );
}

/// 5. Check-in: review guest forms, masked IDs, Form C for foreign nationals.
class CheckInScreen extends ConsumerWidget {
  final String bookingId;
  final String role;
  const CheckInScreen({super.key, required this.bookingId, this.role = 'owner'});
  @override
  Widget build(BuildContext context, WidgetRef ref) => AsyncScreen<GuestForm>(
        title: 'Check-in',
        provider: guestFormProvider(bookingId),
        builder: (context, ref, f) => ListView(padding: const EdgeInsets.all(12), children: [
          ListTile(
            title: Text(f.submitted ? 'Guest form submitted${f.rulesSigned ? ', house rules signed' : ''}' : 'Guest form not submitted yet'),
            subtitle: Text(f.link),
            trailing: IconButton(icon: const Icon(Icons.copy), onPressed: () => Clipboard.setData(ClipboardData(text: f.link))),
          ),
          for (final g in f.guests)
            Card(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                ListTile(
                  title: Text('${humanize(g.name)} · ${g.nationality}'),
                  subtitle: Text(g.id == null ? 'No ID' : '${g.id!.type.name}: ${canViewIds(role) ? g.id!.masked : 'hidden for your role'}'),
                ),
                if (g.needsFormC)
                  ListTile(
                    leading: const Icon(Icons.flag),
                    title: Text(g.formC?.submissionNo == null ? 'Form C due within 24 hours of arrival' : 'Form C submitted: ${g.formC!.submissionNo}'),
                    subtitle: g.formC == null ? null : Text('Passport ${g.formC!.passportNo} · ${g.formC!.visaType} visa ${g.formC!.visaNo} · next: ${g.formC!.nextDestination}'),
                    trailing: g.formC?.submissionNo != null
                        ? null
                        : Wrap(children: [
                            IconButton(icon: const Icon(Icons.open_in_new), tooltip: 'Open FRRO portal', onPressed: () => launchUrl(Uri.parse(FormC.portalUrl))),
                            IconButton(icon: const Icon(Icons.edit_note), tooltip: 'Record submission no.', onPressed: () => _recordFormC(context, ref, g.name)),
                          ]),
                  ),
              ]),
            ),
          const ListTile(leading: Icon(Icons.lock), title: Text('IDs are encrypted on the server, Aadhaar is masked, every view is logged and IDs auto-delete after the retention period.')),
          OutlinedButton.icon(icon: const Icon(Icons.camera_alt), label: const Text('Scan ID at desk'), onPressed: () {}),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: () async {
              final b = (await ref.read(bookingsProvider.future)).firstWhere((b) => b.id == bookingId);
              await ref.read(staysApiProvider).saveBooking(b.copyWith(status: BookingStatus.checkedIn, actualCheckIn: DateTime.now(), event: 'Checked in'));
              ref.invalidate(bookingsProvider);
              if (context.mounted) context.pop();
            },
            child: const Text('Mark checked in'),
          ),
        ]),
      );

  Future<void> _recordFormC(BuildContext context, WidgetRef ref, String guest) async {
    final c = TextEditingController();
    final ok = await showDialog<bool>(context: context, builder: (d) => AlertDialog(
          title: const Text('Form C submission number'),
          content: TextField(controller: c),
          actions: [FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Save'))],
        ));
    if (ok != true) return;
    await ref.read(staysApiProvider).recordFormCSubmission(bookingId, guest, c.text);
    ref.invalidate(guestFormProvider(bookingId));
  }
}

/// 6. Pre-arrival message settings and preview.
class PreArrivalScreen extends StatelessWidget {
  const PreArrivalScreen({super.key});
  @override
  Widget build(BuildContext context) => AsyncScreen<List<PreArrivalConfig>>(
        title: 'Pre-arrival messages',
        provider: preArrivalProvider,
        builder: (context, ref, cs) => ListView(children: [
          for (final c in cs)
            Card(
              child: ListTile(
                title: Text('${c.propertyId} · sent ${c.daysBefore.map((d) => d == 0 ? 'on the day' : '$d days before').join(' and ')}'),
                subtitle: Text('See you soon! Location: ${c.mapsPin}\n${c.landmarks}\nCheck-in from ${c.checkInTime}. Rules: ${c.houseRules}\n'
                    'Caretaker: ${c.caretakerName} ${c.caretakerPhone}. Parking: ${c.parking}\nGuest form and guidebook links included. Balance (if any) payable to the owner at UPI ${c.upiId}.'),
              ),
            ),
        ]),
      );
}
