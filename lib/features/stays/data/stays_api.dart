import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/api/http_api.dart';
import '../domain/stays.dart';

/// Phase 2.2 endpoints (docs/api-phase2.md, "Stays and guests"). PDFs are generated server side.
abstract class StaysApi {
  Future<List<Booking>> bookings();
  Future<Booking> saveBooking(Booking b);
  Future<List<(DateTime, DateTime)>> blockedDates(String propertyId);
  Future<Booking> addPayment(String bookingId, Payment p);
  Future<List<Invoice>> invoices();
  Future<Invoice> createInvoice(String bookingId, {bool creditNote = false});
  Future<GstSettings> gstSettings();
  Future<GuestForm> guestForm(String bookingId);
  Future<FormC> recordFormCSubmission(String bookingId, String guestName, String submissionNo);
  Future<String> pdfUrl(String bookingId, String kind); // confirmation | invoice | formC
  Future<List<PreArrivalConfig>> preArrival();
}

class MockStaysApi implements StaysApi {
  static DateTime _day(int offset) {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day + offset);
  }

  Future<T> _d<T>(T v) => Future.delayed(const Duration(milliseconds: 120), () => v);
  final _gst = const GstSettings(legalName: 'Sahyadri Stays LLP', address: 'Lonavala, Maharashtra', stateCode: '27', gstin: '27ABCDE1234F1Z5');
  final _seq = <String, int>{};
  final List<Invoice> _invoices = [];
  late final List<Booking> _bookings = [
    Booking(id: 'b1', propertyId: 'p1', guestId: 'g1', guestName: 'Amit Shah', checkIn: _day(0), checkOut: _day(2), adults: 6, children: 2,
        status: BookingStatus.confirmed, source: BookingSource.portalLead, securityDeposit: 5000,
        rate: const RateBreakdown(roomRent: 24000, food: 6000, addOns: 2000, discount: 1000),
        payments: [Payment(10000, _day(-10), PayMode.upi, reference: 'UPI123', receivedBy: 'Owner')], timeline: [(_day(-10), 'Booking confirmed'), (_day(-10), 'Advance ₹10000 recorded')]),
    Booking(id: 'b2', propertyId: 'p1', guestId: 'g3', guestName: 'John Miller', checkIn: _day(-1), checkOut: _day(0), status: BookingStatus.checkedIn,
        rate: const RateBreakdown(roomRent: 12000), payments: [Payment(12000, _day(-1), PayMode.cash)], actualCheckIn: _day(-1)),
    Booking(id: 'b3', propertyId: 'p2', guestId: 'g4', guestName: 'Sneha Kulkarni', checkIn: _day(4), checkOut: _day(6), status: BookingStatus.tentative,
        rate: const RateBreakdown(roomRent: 9000, extraPerson: 1000)),
  ];
  final _forms = <String, GuestForm>{
    'b1': const GuestForm(bookingId: 'b1', link: 'https://tripinstays.com/g/tok_b1/form'),
    'b2': GuestForm(bookingId: 'b2', link: 'https://tripinstays.com/g/tok_b2/form', submitted: true, rulesSigned: true, guests: [
      GuestFormEntry(name: 'John Miller', address: 'London, UK', nationality: 'British', id: const IdDocument(IdType.passport, 'P1234567', 'https://signed/x'),
          formC: FormC(passportNo: 'P1234567', visaNo: 'V998', visaType: 'Tourist', issuePlace: 'London', nextDestination: 'Goa',
              issueDate: DateTime(2026, 9, 1), arrivalInIndia: DateTime(2026, 12, 1))),
      const GuestFormEntry(name: 'Ravi Kumar', address: 'Mumbai', id: IdDocument(IdType.aadhaar, '123456789012', 'https://signed/y')),
    ]),
  };

  @override
  Future<List<Booking>> bookings() => _d(List.of(_bookings));
  @override
  Future<Booking> saveBooking(Booking b) async {
    final err = overlapError(b, _bookings, await blockedDates(b.propertyId));
    if (err != null && b.blocksDates) throw StateError(err);
    final i = _bookings.indexWhere((x) => x.id == b.id);
    i < 0 ? _bookings.add(b) : _bookings[i] = b;
    return _d(b);
  }
  @override
  Future<List<(DateTime, DateTime)>> blockedDates(String propertyId) => _d(propertyId == 'p2' ? [(_day(10), _day(12))] : []);
  @override
  Future<Booking> addPayment(String id, Payment p) {
    final i = _bookings.indexWhere((x) => x.id == id);
    return _d(_bookings[i] = _bookings[i].copyWith(payments: [..._bookings[i].payments, p],
        event: '${p.isRefund ? 'Refund' : 'Payment'} ₹${p.amount} (${p.mode.name}) recorded'));
  }
  @override
  Future<List<Invoice>> invoices() => _d(List.of(_invoices));
  @override
  Future<Invoice> createInvoice(String id, {bool creditNote = false}) {
    final b = _bookings.firstWhere((x) => x.id == id);
    final key = '${b.propertyId}-${financialYear(DateTime.now())}-$creditNote';
    _seq[key] = (_seq[key] ?? 0) + 1;
    final inv = buildInvoice(s: _gst, b: b, propertyCode: b.propertyId.toUpperCase(), seq: _seq[key]!, placeOfSupplyState: '27', date: DateTime.now(), creditNote: creditNote);
    _invoices.add(inv);
    return _d(inv);
  }
  @override
  Future<GstSettings> gstSettings() => _d(_gst);
  @override
  Future<GuestForm> guestForm(String id) => _d(_forms[id] ?? GuestForm(bookingId: id, link: 'https://tripinstays.com/g/tok_$id/form'));
  @override
  Future<FormC> recordFormCSubmission(String id, String guestName, String no) {
    final f = _forms[id]!;
    final guests = [
      for (final g in f.guests)
        g.name == guestName && g.formC != null
            ? GuestFormEntry(name: g.name, address: g.address, nationality: g.nationality, purpose: g.purpose, vehicleNo: g.vehicleNo, id: g.id,
                formC: FormC(passportNo: g.formC!.passportNo, visaNo: g.formC!.visaNo, visaType: g.formC!.visaType, issuePlace: g.formC!.issuePlace,
                    nextDestination: g.formC!.nextDestination, issueDate: g.formC!.issueDate, arrivalInIndia: g.formC!.arrivalInIndia, submissionNo: no))
            : g,
    ];
    _forms[id] = GuestForm(bookingId: id, link: f.link, submitted: f.submitted, rulesSigned: f.rulesSigned, guests: guests);
    return _d(guests.firstWhere((g) => g.name == guestName).formC!);
  }
  @override
  Future<String> pdfUrl(String id, String kind) => _d('https://api.tripinstays.com/pdf/$kind/$id.pdf');
  @override
  Future<List<PreArrivalConfig>> preArrival() => _d(const [
        PreArrivalConfig(propertyId: 'p1', mapsPin: 'https://maps.google.com/?q=18.75,73.40', landmarks: 'After Bhushi dam, 2nd left', houseRules: 'No loud music after 10 PM',
            caretakerName: 'Santosh', caretakerPhone: '+919800000010', parking: '3 cars inside gate', upiId: 'sahyadri@okhdfc'),
      ]);
}

/// Bookings and payments from the backend; documents, forms and pre-arrival still use sample data.
class HttpStaysApi extends MockStaysApi {
  @override
  Future<List<Booking>> bookings() async {
    final rows = await Http.call('GET', '/bookings') as List;
    return [
      for (final b in rows)
        () {
          final d = b['data_json'] is String ? jsonDecode(b['data_json']) as Map : const {};
          final r = (d['rate'] ?? const {}) as Map;
          int n(Object? v) => (v as num?)?.toInt() ?? 0;
          return Booking(id: b['id'], propertyId: b['property_id'], guestId: b['guest_id'] ?? '', guestName: b['guest_name'] ?? d['guestName'] ?? 'Guest',
              unit: b['unit'], checkIn: DateTime.parse(b['check_in']), checkOut: DateTime.parse(b['check_out']),
              status: BookingStatus.values.where((s) => s.name == b['status']).firstOrNull ?? BookingStatus.tentative,
              rate: RateBreakdown(roomRent: n(r['roomRent']), extraPerson: n(r['extraPerson']), food: n(r['food']), addOns: n(r['addOns']), discount: n(r['discount']), taxes: n(r['taxes'])),
              payments: [for (final p in (b['payments'] ?? const []) as List) Payment(n(p['amount']), DateTime.parse(p['at']), PayMode.values.byName(p['mode']), isRefund: p['is_refund'] == 1)]);
        }(),
    ];
  }

  @override
  Future<Booking> saveBooking(Booking b) async {
    final exists = (await bookings()).any((x) => x.id == b.id);
    if (exists) {
      await Http.call('PATCH', '/bookings/${b.id}', {'status': b.status.name});
    } else {
      await Http.call('POST', '/bookings', {
        'propertyId': b.propertyId, 'checkIn': b.checkIn.toIso8601String().substring(0, 10), 'checkOut': b.checkOut.toIso8601String().substring(0, 10),
        'status': b.status.name, 'leadId': b.leadId, 'guestName': b.guestName, 'guest': {'name': b.guestName, 'phone': b.guestId},
        'rate': {'roomRent': b.rate.roomRent},
      });
    }
    return b;
  }

  @override
  Future<Booking> addPayment(String id, Payment p) async {
    await Http.call('POST', '/bookings/$id/payments', {'amount': p.amount, 'mode': p.mode.name, 'reference': p.reference, 'isRefund': p.isRefund});
    return (await bookings()).firstWhere((b) => b.id == id);
  }
}

final staysApiProvider = Provider<StaysApi>((_) => useRealApi ? HttpStaysApi() : MockStaysApi());
final bookingsProvider = FutureProvider((ref) => ref.watch(staysApiProvider).bookings());
final invoicesProvider = FutureProvider((ref) => ref.watch(staysApiProvider).invoices());
final preArrivalProvider = FutureProvider((ref) => ref.watch(staysApiProvider).preArrival());
final guestFormProvider = FutureProvider.family<GuestForm, String>((ref, id) => ref.watch(staysApiProvider).guestForm(id));
