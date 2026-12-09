/// Direct bookings the owner takes on their own. TripInStays only keeps the record:
/// it does not take the booking, collect money or charge commission.
const recordedCopy = 'Recorded by you, collected directly';

enum BookingStatus { tentative, confirmed, checkedIn, checkedOut, cancelled, noShow }
enum BookingSource { portalLead, whatsapp, walkIn, repeat, referral, otaOther }
enum PayMode { cash, upi, bankTransfer, cardAtProperty, other }

class RateBreakdown {
  final int roomRent, extraPerson, food, addOns, discount, taxes;
  const RateBreakdown({this.roomRent = 0, this.extraPerson = 0, this.food = 0, this.addOns = 0, this.discount = 0, this.taxes = 0});
  int get total => roomRent + extraPerson + food + addOns - discount + taxes;
}

class Payment {
  final int amount;
  final DateTime at;
  final PayMode mode;
  final String? reference, receiptPhotoUrl, receivedBy;
  final bool isRefund;
  const Payment(this.amount, this.at, this.mode, {this.reference, this.receiptPhotoUrl, this.receivedBy, this.isRefund = false});
}

class Booking {
  final String id, propertyId, guestId, guestName;
  final String? leadId, unit, mealPlan, notes, assignedStaff; // unit null = whole villa
  final DateTime checkIn, checkOut;
  final DateTime? actualCheckIn, actualCheckOut;
  final int adults, children, pets, securityDeposit;
  final RateBreakdown rate;
  final List<Payment> payments;
  final BookingSource source;
  final BookingStatus status;
  final List<(DateTime, String)> timeline;
  const Booking({required this.id, required this.propertyId, required this.guestId, required this.guestName, this.leadId, this.unit,
      this.mealPlan, this.notes, this.assignedStaff, required this.checkIn, required this.checkOut, this.actualCheckIn, this.actualCheckOut,
      this.adults = 2, this.children = 0, this.pets = 0, this.securityDeposit = 0, this.rate = const RateBreakdown(),
      this.payments = const [], this.source = BookingSource.whatsapp, this.status = BookingStatus.tentative, this.timeline = const []});

  int get total => rate.total;
  int get paid => payments.fold(0, (s, p) => s + (p.isRefund ? -p.amount : p.amount));
  int get balance => total - paid;
  int get nights => checkOut.difference(checkIn).inDays;
  bool get blocksDates => status == BookingStatus.tentative || status == BookingStatus.confirmed || status == BookingStatus.checkedIn;

  bool overlaps(Booking o) =>
      o.id != id && o.propertyId == propertyId && o.blocksDates && (unit == null || o.unit == null || unit == o.unit) &&
      checkIn.isBefore(o.checkOut) && o.checkIn.isBefore(checkOut);

  Booking copyWith({BookingStatus? status, List<Payment>? payments, DateTime? actualCheckIn, DateTime? actualCheckOut, String? event}) => Booking(
      id: id, propertyId: propertyId, guestId: guestId, guestName: guestName, leadId: leadId, unit: unit, mealPlan: mealPlan, notes: notes,
      assignedStaff: assignedStaff, checkIn: checkIn, checkOut: checkOut, actualCheckIn: actualCheckIn ?? this.actualCheckIn,
      actualCheckOut: actualCheckOut ?? this.actualCheckOut, adults: adults, children: children, pets: pets, securityDeposit: securityDeposit,
      rate: rate, payments: payments ?? this.payments, source: source, status: status ?? this.status,
      timeline: event == null ? timeline : [...timeline, (DateTime.now(), event)]);
}

/// Returns a conflict message, or null when the dates are free.
String? overlapError(Booking b, List<Booking> existing, List<(DateTime, DateTime)> blocked) {
  final clash = existing.where(b.overlaps).firstOrNull;
  if (clash != null) return 'Overlaps booking for ${clash.guestName}';
  if (blocked.any((r) => b.checkIn.isBefore(r.$2) && r.$1.isBefore(b.checkOut))) return 'Dates are blocked';
  return null;
}

/// Occupancy % for a month across [units] rentable units.
double occupancy(List<Booking> bs, DateTime month, int units) {
  final start = DateTime(month.year, month.month), end = DateTime(month.year, month.month + 1);
  final days = end.difference(start).inDays;
  var booked = 0;
  for (final b in bs.where((b) => b.status != BookingStatus.cancelled && b.status != BookingStatus.noShow)) {
    for (var d = b.checkIn; d.isBefore(b.checkOut); d = d.add(const Duration(days: 1))) {
      if (!d.isBefore(start) && d.isBefore(end)) booked++;
    }
  }
  return units == 0 ? 0 : booked / (days * units);
}

// ---------- GST ----------
enum InvoiceKind { taxInvoice, billOfSupply, creditNote }

class GstSettings {
  final String legalName, address, stateCode;
  final String? gstin; // null = unregistered → bill of supply
  final double ratePercent; // configurable, never hard-coded
  const GstSettings({required this.legalName, required this.address, required this.stateCode, this.gstin, this.ratePercent = 12});
  bool get registered => gstin != null;
}

class Invoice {
  final String number, bookingId;
  final InvoiceKind kind;
  final DateTime date;
  final int taxable, cgst, sgst, igst;
  const Invoice({required this.number, required this.bookingId, required this.kind, required this.date, required this.taxable,
      this.cgst = 0, this.sgst = 0, this.igst = 0});
  int get total => taxable + cgst + sgst + igst;
  static const sac = '996311';
}

/// Financial year label, e.g. 2026-27 (April to March).
String financialYear(DateTime d) {
  final y = d.month >= 4 ? d.year : d.year - 1;
  return '$y-${(y + 1) % 100}';
}

Invoice buildInvoice({required GstSettings s, required Booking b, required String propertyCode, required int seq,
    required String placeOfSupplyState, required DateTime date, bool creditNote = false}) {
  final kind = creditNote ? InvoiceKind.creditNote : (s.registered ? InvoiceKind.taxInvoice : InvoiceKind.billOfSupply);
  final prefix = creditNote ? 'CN' : (s.registered ? 'INV' : 'BOS');
  final number = '$prefix/$propertyCode/${financialYear(date)}/${seq.toString().padLeft(4, '0')}';
  final taxable = b.total - b.rate.taxes;
  if (!s.registered) return Invoice(number: number, bookingId: b.id, kind: kind, date: date, taxable: taxable);
  final tax = (taxable * s.ratePercent / 100).round();
  final intra = placeOfSupplyState == s.stateCode;
  return Invoice(number: number, bookingId: b.id, kind: kind, date: date, taxable: taxable,
      cgst: intra ? tax ~/ 2 : 0, sgst: intra ? tax - tax ~/ 2 : 0, igst: intra ? 0 : tax);
}

// ---------- Check-in ----------
enum IdType { aadhaar, passport, drivingLicence, voterId }

class IdDocument {
  final IdType type;
  final String number, url; // url is a short-lived signed URL from the server
  const IdDocument(this.type, this.number, this.url);
  String get masked => type == IdType.aadhaar ? 'XXXX XXXX ${number.substring(number.length - 4)}' : number;
}

class FormC {
  final String passportNo, visaNo, visaType, issuePlace, nextDestination;
  final DateTime issueDate, arrivalInIndia;
  final String? submissionNo;
  const FormC({required this.passportNo, required this.visaNo, required this.visaType, required this.issuePlace,
      required this.nextDestination, required this.issueDate, required this.arrivalInIndia, this.submissionNo});
  static const portalUrl = 'https://indianfrro.gov.in/frro/FormC';
  /// Must be submitted within 24 hours of arrival.
  DateTime dueBy(DateTime arrival) => arrival.add(const Duration(hours: 24));
}

class GuestFormEntry {
  final String name, address, nationality, purpose;
  final String? vehicleNo;
  final IdDocument? id;
  final FormC? formC;
  const GuestFormEntry({required this.name, required this.address, this.nationality = 'Indian', this.purpose = 'Leisure', this.vehicleNo, this.id, this.formC});
  bool get needsFormC => nationality.toLowerCase() != 'indian';
}

class GuestForm {
  final String bookingId, link;
  final bool submitted, rulesSigned;
  final List<GuestFormEntry> guests;
  const GuestForm({required this.bookingId, required this.link, this.submitted = false, this.rulesSigned = false, this.guests = const []});
  bool get formCPending => guests.any((g) => g.needsFormC && g.formC?.submissionNo == null);
}

bool canViewIds(String role) => role == 'owner' || role == 'manager';

class PreArrivalConfig {
  final String propertyId, mapsPin, landmarks, checkInTime, houseRules, caretakerName, caretakerPhone, parking, upiId;
  final List<int> daysBefore;
  const PreArrivalConfig({required this.propertyId, required this.mapsPin, this.landmarks = '', this.checkInTime = '1 PM',
      this.houseRules = '', required this.caretakerName, required this.caretakerPhone, this.parking = '', this.upiId = '', this.daysBefore = const [2, 0]});
}

/// Payment reminders go 3 and 1 days before check-in while a balance is due.
List<DateTime> reminderDates(Booking b) =>
    b.balance <= 0 ? [] : [3, 1].map((d) => b.checkIn.subtract(Duration(days: d))).toList();
