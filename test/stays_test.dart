import 'package:flutter_test/flutter_test.dart';
import 'package:tripinstays_owner/core/plans/plan_gating.dart';
import 'package:tripinstays_owner/features/stays/domain/stays.dart';
import 'package:tripinstays_owner/features/stays/presentation/stays_gate.dart';

Booking bk(String id, int from, int to, {String? unit, BookingStatus s = BookingStatus.confirmed}) => Booking(
    id: id, propertyId: 'p', guestId: 'g', guestName: id, unit: unit, checkIn: DateTime(2026, 12, from), checkOut: DateTime(2026, 12, to), status: s,
    rate: const RateBreakdown(roomRent: 10000, taxes: 0), payments: [Payment(4000, DateTime(2026, 12, 1), PayMode.upi)]);

void main() {
  test('overlap check', () {
    final a = bk('a', 10, 12);
    expect(overlapError(bk('b', 11, 13), [a], []), isNotNull);
    expect(overlapError(bk('b', 12, 14), [a], []), isNull); // checkout day is free
    expect(overlapError(bk('b', 11, 13), [bk('a', 10, 12, s: BookingStatus.cancelled)], []), isNull);
    expect(overlapError(bk('b', 11, 13, unit: 'R1'), [bk('a', 10, 12, unit: 'R2')], []), isNull);
    expect(overlapError(bk('b', 5, 7), [], [(DateTime(2026, 12, 6), DateTime(2026, 12, 8))]), 'Dates are blocked');
  });
  test('balance and reminders', () {
    final b = bk('a', 10, 12);
    expect(b.balance, 6000);
    expect(reminderDates(b), [DateTime(2026, 12, 7), DateTime(2026, 12, 9)]);
  });
  test('GST intra vs inter state, bill of supply, FY numbering', () {
    const s = GstSettings(legalName: 'X', address: 'Y', stateCode: '27', gstin: '27AAA', ratePercent: 12);
    final intra = buildInvoice(s: s, b: bk('a', 10, 12), propertyCode: 'P1', seq: 7, placeOfSupplyState: '27', date: DateTime(2027, 2, 1));
    expect(intra.number, 'INV/P1/2026-27/0007');
    expect(intra.cgst + intra.sgst, 1200);
    final inter = buildInvoice(s: s, b: bk('a', 10, 12), propertyCode: 'P1', seq: 1, placeOfSupplyState: '29', date: DateTime(2027, 4, 1));
    expect(inter.igst, 1200);
    expect(inter.number, 'INV/P1/2027-28/0001');
    const un = GstSettings(legalName: 'X', address: 'Y', stateCode: '27');
    final bos = buildInvoice(s: un, b: bk('a', 10, 12), propertyCode: 'P1', seq: 1, placeOfSupplyState: '27', date: DateTime(2027, 2, 1));
    expect(bos.kind, InvoiceKind.billOfSupply);
    expect(bos.total, 10000);
  });
  test('Aadhaar masking, ID roles, Form C', () {
    expect(const IdDocument(IdType.aadhaar, '123456789012', '').masked, 'XXXX XXXX 9012');
    expect(canViewIds('staff'), isFalse);
    expect(const GuestFormEntry(name: 'J', address: 'L', nationality: 'British').needsFormC, isTrue);
  });
  test('free plan booking trial', () {
    expect(canAddBooking(const Subscription(BasePlan.free), 4), isTrue);
    expect(canAddBooking(const Subscription(BasePlan.free), 5), isFalse);
    expect(canAddBooking(const Subscription(BasePlan.pro), 50), isTrue);
  });
  test('occupancy', () {
    expect(occupancy([bk('a', 1, 16)], DateTime(2026, 12), 1), closeTo(15 / 31, 1e-9));
  });
}
