import 'package:tripinstays_owner/app/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../core/api/api_service.dart';
import '../../../core/plans/plan_gating.dart';
import '../../../core/widgets/async_list.dart';
import '../../leads/domain/lead.dart';
import '../data/stays_api.dart';
import '../domain/stays.dart';
import 'stays_gate.dart';

final _d = DateFormat('d MMM');

Color statusColor(BookingStatus s) => switch (s) {
      BookingStatus.tentative => Colors.amber,
      BookingStatus.confirmed => Colors.green,
      BookingStatus.checkedIn => Colors.blue,
      BookingStatus.checkedOut => Colors.grey,
      BookingStatus.cancelled || BookingStatus.noShow => Colors.red,
    };

/// 1. Booking register with filters.
class BookingsScreen extends ConsumerStatefulWidget {
  const BookingsScreen({super.key});
  @override
  ConsumerState<BookingsScreen> createState() => _BS();
}

class _BS extends ConsumerState<BookingsScreen> {
  BookingStatus? filter;
  @override
  Widget build(BuildContext context) => AsyncScreen<List<Booking>>(
        title: 'Bookings',
        provider: bookingsProvider,
        fab: FloatingActionButton.extended(icon: const Icon(Icons.add), label: const Text('Record booking'), onPressed: () => context.push('/bookings/new')),
        builder: (context, ref, bs) => ListView(children: [
          const ListTile(leading: Icon(Icons.info_outline), title: Text('$recordedCopy. TripInStays takes no booking, payment or commission.')),
          Wrap(spacing: 6, children: [
            for (final s in BookingStatus.values) FilterChip(label: Text(humanize(s.name)), selected: filter == s, onSelected: (v) => setState(() => filter = v ? s : null)),
          ]),
          for (final b in bs.where((b) => filter == null || b.status == filter))
            ListTile(
              leading: CircleAvatar(backgroundColor: statusColor(b.status), radius: 6),
              title: Text('${b.guestName} · ${_d.format(b.checkIn)}–${_d.format(b.checkOut)}'),
              subtitle: Text('${b.propertyId} · ${humanize(b.status.name)} · balance ₹${b.balance}'),
              onTap: () => context.push('/bookings/${b.id}'),
            ),
        ]),
      );
}

/// Create a booking (blank, or prefilled from a lead via ?leadId=).
class NewBookingScreen extends ConsumerStatefulWidget {
  final String? leadId;
  const NewBookingScreen({super.key, this.leadId});
  @override
  ConsumerState<NewBookingScreen> createState() => _NB();
}

class _NB extends ConsumerState<NewBookingScreen> {
  final name = TextEditingController(), phone = TextEditingController(), rent = TextEditingController(text: '10000'), advance = TextEditingController(text: '0');
  String property = 'p1';
  DateTimeRange? dates;
  BookingStatus status = BookingStatus.confirmed;
  String? error;
  Lead? lead;

  @override
  void initState() {
    super.initState();
    if (widget.leadId != null) {
      ref.read(apiProvider).leads().then((ls) {
        lead = ls.where((l) => l.id == widget.leadId).firstOrNull;
        if (lead != null) {
          setState(() {
            name.text = lead!.name;
            phone.text = lead!.phone;
            property = lead!.propertyId;
          });
        }
      });
    }
  }

  Future<void> save() async {
    final all = await ref.read(bookingsProvider.future);
    final now = DateTime.now();
    final thisMonth = all.where((b) => b.checkIn.month == now.month && b.checkIn.year == now.year).length;
    if (!canAddBooking(ref.read(subscriptionProvider), thisMonth)) {
      setState(() => error = 'Free plan: $freeBookingsPerMonth bookings a month. Upgrade to Pro for unlimited.');
      return;
    }
    final r = dates ?? DateTimeRange(start: now, end: now.add(const Duration(days: 1)));
    final adv = int.tryParse(advance.text) ?? 0;
    final b = Booking(
      id: 'b${now.millisecondsSinceEpoch}', propertyId: property, guestId: phone.text, guestName: name.text, leadId: lead?.id,
      checkIn: r.start, checkOut: r.end, status: status, source: lead == null ? BookingSource.walkIn : BookingSource.portalLead,
      rate: RateBreakdown(roomRent: int.tryParse(rent.text) ?? 0),
      payments: adv > 0 ? [Payment(adv, now, PayMode.upi)] : [], timeline: [(now, 'Booking recorded')],
    );
    try {
      await ref.read(staysApiProvider).saveBooking(b);
      // Confirming marks the lead Confirmed and updates the guest profile.
      if (lead != null && status == BookingStatus.confirmed) {
        final api = ref.read(apiProvider);
        await api.upsertGuestFromLead(await api.updateLeadStatus(lead!.id, LeadStatus.confirmed));
      }
      ref.invalidate(bookingsProvider);
      if (mounted) context.pop();
    } on StateError catch (e) {
      setState(() => error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Record booking')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          TextField(controller: name, decoration: const InputDecoration(labelText: 'Guest name')),
          const SizedBox(height: 10),
          TextField(controller: phone, decoration: const InputDecoration(labelText: 'Guest mobile'), keyboardType: TextInputType.phone),
          const SizedBox(height: 10),
          DropdownButtonFormField(value: property, decoration: const InputDecoration(labelText: 'Property'), items: const [
            DropdownMenuItem(value: 'p1', child: Text('Lonavala Villa')),
            DropdownMenuItem(value: 'p2', child: Text('Alibaug Cottage')),
          ], onChanged: (v) => property = v!),
          ListTile(
            title: Text(dates == null ? 'Pick dates' : '${_d.format(dates!.start)} – ${_d.format(dates!.end)}'),
            trailing: const Icon(Icons.date_range),
            onTap: () async {
              final r = await showDateRangePicker(context: context, firstDate: DateTime(2025), lastDate: DateTime(2030));
              if (r != null) setState(() => dates = r);
            },
          ),
          TextField(controller: rent, decoration: const InputDecoration(labelText: 'Room rent ₹'), keyboardType: TextInputType.number),
          TextField(controller: advance, decoration: const InputDecoration(labelText: 'Advance received ₹', helperText: recordedCopy), keyboardType: TextInputType.number),
          DropdownButtonFormField(value: status, decoration: const InputDecoration(labelText: 'Status'),
              items: [for (final s in [BookingStatus.tentative, BookingStatus.confirmed]) DropdownMenuItem(value: s, child: Text(humanize(s.name)))], onChanged: (v) => status = v!),
          if (error != null) Padding(padding: const EdgeInsets.all(8), child: Text(error!, style: const TextStyle(color: Colors.red))),
          const SizedBox(height: 16),
          FilledButton(onPressed: save, child: const Text('Save')),
        ]),
      );
}

/// Booking detail with timeline, payments, documents and status actions.
class BookingDetailScreen extends ConsumerWidget {
  final String id;
  const BookingDetailScreen({super.key, required this.id});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final b = ref.watch(bookingsProvider).valueOrNull?.where((b) => b.id == id).firstOrNull;
    if (b == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final api = ref.read(staysApiProvider);
    Future<void> setStatus(BookingStatus s, String event) async {
      final now = DateTime.now();
      await api.saveBooking(b.copyWith(status: s, event: event,
          actualCheckIn: s == BookingStatus.checkedIn ? now : null, actualCheckOut: s == BookingStatus.checkedOut ? now : null));
      ref.invalidate(bookingsProvider);
    }
    Future<void> doc(String kind, {bool creditNote = false}) async {
      if (kind == 'invoice') {
        await api.createInvoice(b.id, creditNote: creditNote);
        ref.invalidate(invoicesProvider);
      }
      final url = await api.pdfUrl(b.id, kind);
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$kind PDF ready, sending on WhatsApp: $url')));
    }

    return Scaffold(
      appBar: AppBar(title: Text(b.guestName)),
      body: ListView(padding: const EdgeInsets.all(12), children: [
        Text('${b.propertyId}${b.unit == null ? ' (whole villa)' : ' · ${b.unit}'} · ${_d.format(b.checkIn)}–${_d.format(b.checkOut)} · ${b.nights} nights'),
        Text('${b.adults} adults, ${b.children} children, ${b.pets} pets · ${humanize(b.source.name)} · ${humanize(b.status.name)}'),
        const Divider(),
        Text('Rent ₹${b.rate.roomRent} · extra ₹${b.rate.extraPerson} · food ₹${b.rate.food} · add-ons ₹${b.rate.addOns} · discount ₹${b.rate.discount} · taxes ₹${b.rate.taxes}'),
        Text('Total ₹${b.total} · paid ₹${b.paid} · balance ₹${b.balance} · deposit ₹${b.securityDeposit}', style: Theme.of(context).textTheme.titleMedium),
        const Text(recordedCopy, style: TextStyle(fontStyle: FontStyle.italic)),
        Wrap(spacing: 8, children: [
          OutlinedButton(onPressed: () => _recordPayment(context, ref, b), child: const Text('Record payment')),
          OutlinedButton(onPressed: () => _recordPayment(context, ref, b, refund: true), child: const Text('Record refund')),
          if (b.status == BookingStatus.tentative) FilledButton(onPressed: () => setStatus(BookingStatus.confirmed, 'Confirmed'), child: const Text('Confirm')),
          if (b.status == BookingStatus.confirmed) FilledButton(onPressed: () => context.push('/checkin/${b.id}'), child: const Text('Check in')),
          if (b.status == BookingStatus.checkedIn) FilledButton(onPressed: () => setStatus(BookingStatus.checkedOut, 'Checked out; thank-you and review request queued'), child: const Text('Check out')),
          if (b.blocksDates) TextButton(onPressed: () => setStatus(BookingStatus.cancelled, 'Cancelled'), child: const Text('Cancel')),
        ]),
        const Divider(),
        Wrap(spacing: 8, children: [
          ActionChip(avatar: const Icon(Icons.picture_as_pdf), label: const Text('Confirmation'), onPressed: () => doc('confirmation')),
          ActionChip(avatar: const Icon(Icons.receipt_long), label: const Text('Invoice'), onPressed: () => doc('invoice')),
          if (b.securityDeposit > 0) ActionChip(avatar: const Icon(Icons.savings), label: const Text('Deposit refund'), onPressed: () => context.push('/deposit/${b.id}')),
          if (b.status == BookingStatus.cancelled) ActionChip(label: const Text('Credit note'), onPressed: () => doc('invoice', creditNote: true)),
        ]),
        const Divider(),
        const Text('Payments'),
        for (final p in b.payments)
          ListTile(title: Text('${p.isRefund ? 'Refund' : 'Received'} ₹${p.amount} · ${humanize(p.mode.name)}'), subtitle: Text('${_d.format(p.at)} ${p.reference ?? ''} ${p.receivedBy ?? ''}')),
        const Text('Reminders'),
        for (final r in reminderDates(b)) ListTile(leading: const Icon(Icons.alarm), title: Text('Balance reminder on ${_d.format(r)} with your UPI ID')),
        const Text('Timeline'),
        for (final t in b.timeline) ListTile(title: Text(t.$2), subtitle: Text(DateFormat.yMMMd().add_jm().format(t.$1))),
      ]),
    );
  }

  Future<void> _recordPayment(BuildContext context, WidgetRef ref, Booking b, {bool refund = false}) async {
    final amt = TextEditingController(text: refund ? '' : '${b.balance}'), refCtl = TextEditingController();
    var mode = PayMode.upi;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(refund ? 'Record refund' : 'Record payment received'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: amt, decoration: const InputDecoration(labelText: 'Amount ₹'), keyboardType: TextInputType.number, inputFormatters: [FilteringTextInputFormatter.digitsOnly]),
          DropdownButtonFormField(value: mode, items: [for (final m in PayMode.values) DropdownMenuItem(value: m, child: Text(humanize(m.name)))], onChanged: (v) => mode = v!),
          TextField(controller: refCtl, decoration: const InputDecoration(labelText: 'Reference no.')),
          const Text(recordedCopy),
        ]),
        actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Save'))],
      ),
    );
    if (ok != true) return;
    await ref.read(staysApiProvider).addPayment(b.id, Payment(int.tryParse(amt.text) ?? 0, DateTime.now(), mode, reference: refCtl.text, receivedBy: 'Owner', isRefund: refund));
    ref.invalidate(bookingsProvider);
  }
}

/// 3. Dues list.
class DuesScreen extends StatelessWidget {
  const DuesScreen({super.key});
  @override
  Widget build(BuildContext context) => AsyncScreen<List<Booking>>(
        title: 'Dues',
        provider: bookingsProvider,
        builder: (context, ref, bs) => ListView(children: [
          for (final b in bs.where((b) => b.balance > 0 && b.blocksDates))
            ListTile(title: Text('${b.guestName} · ₹${b.balance}'), subtitle: Text('Check-in ${_d.format(b.checkIn)}'), onTap: () => context.push('/bookings/${b.id}')),
        ]),
      );
}

/// 4. Invoice register with CSV export for the CA.
class InvoicesScreen extends StatelessWidget {
  const InvoicesScreen({super.key});
  static String toCsv(List<Invoice> xs) => [
        'Number,Date,Kind,SAC,Taxable,CGST,SGST,IGST,Total',
        for (final i in xs) '${i.number},${DateFormat('yyyy-MM-dd').format(i.date)},${humanize(i.kind.name)},${Invoice.sac},${i.taxable},${i.cgst},${i.sgst},${i.igst},${i.total}',
      ].join('\n');
  @override
  Widget build(BuildContext context) => AsyncScreen<List<Invoice>>(
        title: 'Invoices',
        provider: invoicesProvider,
        fab: Builder(builder: (context) => FloatingActionButton.extended(
              icon: const Icon(Icons.download),
              label: const Text('Export CSV'),
              onPressed: () async {
                final xs = await ProviderScope.containerOf(context).read(invoicesProvider.future);
                await Clipboard.setData(ClipboardData(text: toCsv(xs)));
                if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('CSV copied; share it with your CA')));
              },
            )),
        builder: (context, ref, xs) => ListView(children: [
          for (final i in xs) ListTile(title: Text(i.number), subtitle: Text('${humanize(i.kind.name)} · taxable ₹${i.taxable} · CGST ${i.cgst} SGST ${i.sgst} IGST ${i.igst}'), trailing: Text('₹${i.total}')),
        ]),
      );
}
