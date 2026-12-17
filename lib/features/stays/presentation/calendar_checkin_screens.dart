import 'package:tripinstays_owner/app/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/widgets/async_list.dart';
import '../data/stays_api.dart';
import '../domain/stays.dart';
import 'bookings_screens.dart';

/// 2. Occupancy calendar: properties as rows, dates as columns, coloured by status.
class OccupancyCalendarScreen extends ConsumerStatefulWidget {
  const OccupancyCalendarScreen({super.key});
  @override
  ConsumerState<OccupancyCalendarScreen> createState() => _Cal();
}

class _Cal extends ConsumerState<OccupancyCalendarScreen> {
  DateTime month = DateTime(DateTime.now().year, DateTime.now().month);
  bool week = false;
  static const props = {'p1': 'Lonavala Villa', 'p2': 'Alibaug Cottage'};

  @override
  Widget build(BuildContext context) => AsyncScreen<List<Booking>>(
        title: 'Occupancy',
        provider: bookingsProvider,
        builder: (context, ref, bs) {
          final start = week ? DateTime.now().subtract(Duration(days: DateTime.now().weekday - 1)) : month;
          final days = week ? 7 : DateTime(month.year, month.month + 1).difference(month).inDays;
          final revenue = bs.where((b) => b.checkIn.month == month.month && b.blocksDates).fold(0, (s, b) => s + b.total);
          return ListView(children: [
            Row(children: [
              IconButton(icon: const Icon(Icons.chevron_left), onPressed: () => setState(() => month = DateTime(month.year, month.month - 1))),
              Text(DateFormat.yMMMM().format(month)),
              IconButton(icon: const Icon(Icons.chevron_right), onPressed: () => setState(() => month = DateTime(month.year, month.month + 1))),
              const Spacer(),
              TextButton(onPressed: () => setState(() => week = !week), child: Text(week ? 'Month' : 'Week')),
            ]),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text('Occupancy ${(occupancy(bs, month, props.length) * 100).round()}% · recorded revenue ₹$revenue'),
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Column(children: [
                for (final p in props.entries)
                  Row(children: [
                    SizedBox(width: 110, child: Text(p.value, overflow: TextOverflow.ellipsis)),
                    for (var i = 0; i < days; i++) _cell(context, bs, p.key, DateTime(start.year, start.month, start.day + i)),
                  ]),
              ]),
            ),
            ListTile(
              leading: const Icon(Icons.share),
              title: const Text('Share availability on WhatsApp'),
              onTap: () {
                final free = [for (var i = 0; i < days; i++) DateTime(start.year, start.month, start.day + i)]
                    .where((d) => !bs.any((b) => b.propertyId == 'p1' && b.blocksDates && !d.isBefore(b.checkIn) && d.isBefore(b.checkOut)));
                Clipboard.setData(ClipboardData(text: 'Lonavala Villa free dates: ${free.map(DateFormat('d MMM').format).join(', ')}'));
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Availability text copied')));
              },
            ),
          ]);
        },
      );

  Widget _cell(BuildContext context, List<Booking> bs, String prop, DateTime d) {
    final b = bs.where((b) => b.propertyId == prop && b.status != BookingStatus.cancelled && !d.isBefore(b.checkIn) && d.isBefore(b.checkOut)).firstOrNull;
    return InkWell(
      onTap: () => context.push(b == null ? '/bookings/new' : '/bookings/${b.id}'),
      child: Container(
        width: 30, height: 34, margin: const EdgeInsets.all(1), alignment: Alignment.center,
        color: b == null ? Colors.black12 : statusColor(b.status).withValues(alpha: .6),
        child: Text('${d.day}', style: const TextStyle(fontSize: 11)),
      ),
    );
  }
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
