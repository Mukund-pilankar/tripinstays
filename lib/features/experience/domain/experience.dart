// Guest experience: add-ons, food, in-stay orders and deposit refunds are REQUESTS and RECORDS.
// The guest pays the owner directly. No gateway, no commission.

class PriceItem {
  final String name;
  final int? priceInr; // null = included
  const PriceItem(this.name, [this.priceInr]);
}

class PriceBreakdown {
  final int baseRate, taxesPercent, securityDeposit;
  final List<PriceItem> included, extras;
  const PriceBreakdown({required this.baseRate, this.taxesPercent = 12, this.securityDeposit = 0, this.included = const [], this.extras = const []});
  int get allInclusive => baseRate + (baseRate * taxesPercent / 100).round();
}

class Policy {
  final String key, label;
  final bool allowed;
  final String note;
  const Policy(this.key, this.label, this.allowed, [this.note = '']);
}

const policyKeys = ['pets', 'unmarried_couples', 'groups', 'alcohol', 'loud_music', 'outside_food', 'smoking', 'early_late_checkin', 'cancellation', 'id_required'];

class NearbyPlace {
  final String category, name;
  final double km;
  const NearbyPlace(this.category, this.name, this.km);
}

class LocationInfo {
  final double lat, lng;
  final String landmarks, parkingType;
  final int parkingCars;
  final List<NearbyPlace> nearby;
  const LocationInfo({required this.lat, required this.lng, this.landmarks = '', this.parkingType = 'Covered', this.parkingCars = 0, this.nearby = const []});
}

class VideoTour {
  final String title, url, coverUrl;
  final String? roomName;
  const VideoTour(this.title, this.url, this.coverUrl, [this.roomName]);
  bool get isLink => url.contains('youtube') || url.contains('youtu.be') || url.contains('instagram');
}

enum VerificationStatus { notStarted, submitted, verified, rejected }

class Verification {
  final VerificationStatus property, owner;
  final List<String> missing;
  const Verification(this.property, this.owner, this.missing);
}

/// Trusted Host score inputs (server computes; app mirrors the formula for tips).
class TrustInputs {
  final double replyRate; // 0..1
  final int medianResponseMin, reviewCount;
  final double rating; // 0..5
  final bool propertyVerified, ownerVerified;
  final double cancellationRate; // 0..1, owner-initiated
  const TrustInputs({required this.replyRate, required this.medianResponseMin, required this.rating, required this.reviewCount,
      required this.propertyVerified, required this.ownerVerified, required this.cancellationRate});
}

/// Weights: reply 25, response time 20, rating 25, review count 10, verification 10, cancellations 10.
Map<String, int> trustBreakdown(TrustInputs t) {
  final resp = t.medianResponseMin <= 15 ? 1.0 : t.medianResponseMin >= 240 ? 0.0 : 1 - (t.medianResponseMin - 15) / 225;
  return {
    'Reply rate': (25 * t.replyRate).round(),
    'Response time': (20 * resp).round(),
    'Review rating': (25 * (t.rating / 5)).round(),
    'Review count': (10 * (t.reviewCount.clamp(0, 50) / 50)).round(),
    'Verification': (t.propertyVerified ? 5 : 0) + (t.ownerVerified ? 5 : 0),
    'Cancellations': (10 * (1 - (t.cancellationRate * 5).clamp(0, 1))).round(),
  };
}

int trustScore(TrustInputs t) => trustBreakdown(t).values.fold(0, (a, b) => a + b).clamp(0, 100);

List<String> trustTips(TrustInputs t) => [
      if (t.replyRate < .9) 'Reply to every enquiry: turn on instant auto-reply.',
      if (t.medianResponseMin > 15) 'Reply within 15 minutes to earn the fast-response badge.',
      if (t.reviewCount < 20) 'Ask every guest for a review after check-out.',
      if (!t.propertyVerified) 'Upload ownership or lease proof to get Verified property.',
      if (!t.ownerVerified) 'Complete owner KYC to get Verified owner.',
      if (t.cancellationRate > .02) 'Avoid cancelling confirmed guests.',
    ];

String responseBadge(int medianMin) =>
    medianMin <= 15 ? 'Usually replies within 15 min' : medianMin <= 60 ? 'Usually replies within an hour' : 'Usually replies within a day';

enum MealType { veg, nonVeg, jain }

class CatalogItem {
  final String id, name, category; // bbq, bonfire, decoration, cake, mattress, early_checkin, pickup, meal
  final int priceInr, leadTimeHours;
  final String? photoUrl;
  final MealType? mealType;
  final bool available;
  const CatalogItem({required this.id, required this.name, required this.category, required this.priceInr, this.leadTimeHours = 24, this.photoUrl, this.mealType, this.available = true});
}

enum RequestStatus { pending, accepted, declined, modified }
enum OrderStatus { newOrder, preparing, served }

class OrderRequest {
  final String id, bookingId, guestName, itemId, itemName;
  final int qty, priceInr;
  final bool inStay; // in-stay menu order vs pre-order
  final RequestStatus status;
  final OrderStatus orderStatus;
  const OrderRequest({required this.id, required this.bookingId, required this.guestName, required this.itemId, required this.itemName,
      this.qty = 1, required this.priceInr, this.inStay = false, this.status = RequestStatus.pending, this.orderStatus = OrderStatus.newOrder});
  int get total => qty * priceInr;
  OrderRequest copyWith({RequestStatus? status, OrderStatus? orderStatus, int? qty}) => OrderRequest(id: id, bookingId: bookingId, guestName: guestName,
      itemId: itemId, itemName: itemName, qty: qty ?? this.qty, priceInr: priceInr, inStay: inStay, status: status ?? this.status, orderStatus: orderStatus ?? this.orderStatus);
}

/// Whether a pre-order can still be met given lead time.
bool meetsLeadTime(CatalogItem i, DateTime now, DateTime needed) => needed.difference(now).inHours >= i.leadTimeHours;

class Guidebook {
  final String wifiName, wifiPassword, houseRules, checkoutSteps, link;
  final Map<String, String> howTos; // geyser, AC, pool, TV
  final List<NearbyPlace> eatVisit;
  final Map<String, String> emergency; // hospital, police, fire, caretaker, owner, first-aid, extinguisher, pool rules
  const Guidebook({required this.wifiName, required this.wifiPassword, this.houseRules = '', this.checkoutSteps = '', required this.link,
      this.howTos = const {}, this.eatVisit = const [], this.emergency = const {}});
}

/// "Need help" WhatsApp link with the booking reference prefilled.
String helpLink(String caretakerPhone, String bookingRef) =>
    'https://wa.me/${caretakerPhone.replaceAll('+', '')}?text=${Uri.encodeComponent('Help needed - booking $bookingRef')}';

class Deduction {
  final String reason;
  final int amount;
  final List<String> photos;
  const Deduction(this.reason, this.amount, [this.photos = const []]);
}

class DepositRefund {
  final int deposit;
  final List<Deduction> deductions;
  final List<String> checkInPhotos, checkOutPhotos;
  final String mode;
  final DateTime? refundedAt;
  const DepositRefund({required this.deposit, this.deductions = const [], this.checkInPhotos = const [], this.checkOutPhotos = const [], this.mode = 'upi', this.refundedAt});
  int get refundAmount => (deposit - deductions.fold(0, (s, d) => s + d.amount)).clamp(0, deposit).toInt();
}

class Review {
  final String id, guestName, text;
  final int stars;
  final List<String> photos;
  final String? ownerReply;
  const Review({required this.id, required this.guestName, required this.stars, this.text = '', this.photos = const [], this.ownerReply});
  /// 4–5 star guests also get the Google review link. Low ratings are never hidden on the portal.
  bool get showGoogleLink => stars >= 4;
}

class RepeatOffer {
  final String text;
  final DateTime validUntil;
  final bool enabled;
  const RepeatOffer(this.text, this.validUntil, [this.enabled = true]);
}

/// "Stayed 2 times, last in March" flag for a returning guest's new lead.
String? repeatFlag(int stays, DateTime? lastStay) {
  if (stays == 0 || lastStay == null) return null;
  const months = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
  return 'Stayed $stays time${stays == 1 ? '' : 's'}, last in ${months[lastStay.month - 1]}';
}
