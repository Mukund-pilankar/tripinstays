import '../../../core/api/http_api.dart';
import '../../../core/api/live_records.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../domain/experience.dart';

/// Phase 2.3 endpoints (docs/api-phase2.md, "Guest experience").
abstract class ExperienceApi {
  Future<PriceBreakdown> price(String propertyId);
  Future<List<Policy>> policies(String propertyId);
  Future<List<Policy>> savePolicy(String propertyId, Policy p);
  Future<LocationInfo> location(String propertyId);
  Future<List<VideoTour>> videos(String propertyId);
  Future<VideoTour> addVideo(String propertyId, VideoTour v);
  Future<Verification> verification();
  Future<TrustInputs> trustInputs();
  Future<List<CatalogItem>> catalog(String propertyId);
  Future<List<OrderRequest>> orders();
  Future<OrderRequest> updateOrder(OrderRequest o);
  Future<Guidebook> guidebook(String propertyId);
  Future<DepositRefund> depositRefund(String bookingId);
  Future<DepositRefund> saveDepositRefund(String bookingId, DepositRefund r);
  Future<List<Review>> reviews();
  Future<Review> replyReview(String id, String reply);
  Future<RepeatOffer> repeatOffer();
  Future<RepeatOffer> saveRepeatOffer(RepeatOffer o);
}

class MockExperienceApi implements ExperienceApi {
  Future<T> _d<T>(T v) => Future.delayed(const Duration(milliseconds: 100), () => v);
  final _policies = <Policy>[
    const Policy('pets', 'Pets allowed', true, 'Max 2, ₹500 cleaning'),
    const Policy('unmarried_couples', 'Unmarried couples', true, 'Valid ID for both'),
    const Policy('groups', 'Groups / bachelors', false, 'Families preferred'),
    const Policy('alcohol', 'Alcohol', true, 'Inside the villa only'),
    const Policy('loud_music', 'Loud music', false, 'Quiet hours 10 PM–7 AM'),
    const Policy('outside_food', 'Outside food', true),
    const Policy('smoking', 'Smoking', false, 'Garden only'),
    const Policy('early_late_checkin', 'Early / late check-in', true, '₹1,000 subject to availability'),
    const Policy('cancellation', 'Free cancellation', true, 'Up to 7 days before; 50% after'),
    const Policy('id_required', 'ID for all adults', true, 'Original government ID'),
  ];
  final _videos = <VideoTour>[const VideoTour('Villa walkthrough', 'https://youtu.be/demo', 'https://img/cover.jpg')];
  late final _orders = <OrderRequest>[
    const OrderRequest(id: 'o1', bookingId: 'b1', guestName: 'Amit Shah', itemId: 'c1', itemName: 'BBQ (veg)', priceInr: 2500),
    const OrderRequest(id: 'o2', bookingId: 'b2', guestName: 'John Miller', itemId: 'c5', itemName: 'Masala chai', qty: 4, priceInr: 40, inStay: true, status: RequestStatus.accepted),
  ];
  var _deposit = const DepositRefund(deposit: 5000, checkInPhotos: ['in1.jpg', 'in2.jpg']);
  final _reviews = <Review>[
    const Review(id: 'r1', guestName: 'Amit Shah', stars: 5, text: 'Lovely pool and great food'),
    const Review(id: 'r2', guestName: 'Karan Joshi', stars: 2, text: 'Geyser was not working'),
  ];
  var _offer = RepeatOffer('10% off or free breakfast for returning guests', DateTime(2027, 3, 31));

  @override
  Future<PriceBreakdown> price(String id) => _d(const PriceBreakdown(baseRate: 12000, securityDeposit: 5000,
      included: [PriceItem('Breakfast'), PriceItem('Pool'), PriceItem('Wi-Fi'), PriceItem('Parking'), PriceItem('Caretaker'), PriceItem('Cleaning')],
      extras: [PriceItem('Lunch/dinner per person', 450), PriceItem('Extra person', 1000), PriceItem('Bonfire', 800)]));
  @override
  Future<List<Policy>> policies(String id) => _d(List.of(_policies));
  @override
  Future<List<Policy>> savePolicy(String id, Policy p) {
    _policies[_policies.indexWhere((x) => x.key == p.key)] = p;
    return _d(List.of(_policies));
  }
  @override
  Future<LocationInfo> location(String id) => _d(const LocationInfo(lat: 18.7546, lng: 73.4062, landmarks: 'After Bhushi dam, 2nd left after the temple',
      parkingCars: 3, nearby: [NearbyPlace('Station', 'Lonavala', 4.2), NearbyPlace('Airport', 'Pune', 68), NearbyPlace('Attraction', 'Tiger Point', 9.5),
        NearbyPlace('Hospital', 'Sanjeevani Hospital', 3.8), NearbyPlace('ATM', 'HDFC ATM', 2.1), NearbyPlace('Restaurant', 'Kinara Dhaba', 1.5)]));
  @override
  Future<List<VideoTour>> videos(String id) => _d(List.of(_videos));
  @override
  Future<VideoTour> addVideo(String id, VideoTour v) {
    _videos.add(v);
    return _d(v);
  }
  @override
  Future<Verification> verification() => _d(const Verification(VerificationStatus.submitted, VerificationStatus.notStarted, ['Owner PAN or Aadhaar KYC', 'Video call slot']));
  @override
  Future<TrustInputs> trustInputs() => _d(const TrustInputs(replyRate: .82, medianResponseMin: 47, rating: 4.4, reviewCount: 18, propertyVerified: false, ownerVerified: false, cancellationRate: 0));
  @override
  Future<List<CatalogItem>> catalog(String id) => _d(const [
        CatalogItem(id: 'c1', name: 'BBQ', category: 'bbq', priceInr: 2500, leadTimeHours: 24),
        CatalogItem(id: 'c2', name: 'Bonfire', category: 'bonfire', priceInr: 800, leadTimeHours: 6),
        CatalogItem(id: 'c3', name: 'Birthday decoration', category: 'decoration', priceInr: 3500, leadTimeHours: 48),
        CatalogItem(id: 'c4', name: 'Dinner thali (Jain)', category: 'meal', priceInr: 450, mealType: MealType.jain, leadTimeHours: 4),
        CatalogItem(id: 'c5', name: 'Masala chai', category: 'meal', priceInr: 40, mealType: MealType.veg, leadTimeHours: 0),
        CatalogItem(id: 'c6', name: 'Pickup from Lonavala station', category: 'pickup', priceInr: 600, leadTimeHours: 12),
      ]);
  @override
  Future<List<OrderRequest>> orders() => _d(List.of(_orders));
  @override
  Future<OrderRequest> updateOrder(OrderRequest o) {
    _orders[_orders.indexWhere((x) => x.id == o.id)] = o;
    return _d(o);
  }
  @override
  Future<Guidebook> guidebook(String id) => _d(const Guidebook(wifiName: 'Sahyadri_5G', wifiPassword: 'stay2026', link: 'https://tripinstays.com/g/guide/p1',
      houseRules: 'No loud music after 10 PM. No smoking indoors.', checkoutSteps: 'Switch off AC and geyser, hand keys to caretaker.',
      howTos: {'Geyser': 'Switch on 15 min before use (red switch, bathroom)', 'Pool': 'Open 7 AM–8 PM, no glass near pool'},
      eatVisit: [NearbyPlace('Eat', 'Kinara Dhaba', 1.5), NearbyPlace('Visit', 'Tiger Point', 9.5)],
      emergency: {'Hospital': 'Sanjeevani, 02114 270000', 'Police': '100 / 112', 'Fire': '101', 'Caretaker': 'Santosh +919800000010',
        'First-aid kit': 'Kitchen, top shelf', 'Fire extinguisher': 'Near main door', 'Pool safety': 'Children only with adults'}));
  @override
  Future<DepositRefund> depositRefund(String id) => _d(_deposit);
  @override
  Future<DepositRefund> saveDepositRefund(String id, DepositRefund r) => _d(_deposit = r);
  @override
  Future<List<Review>> reviews() => _d(List.of(_reviews));
  @override
  Future<Review> replyReview(String id, String reply) {
    final i = _reviews.indexWhere((r) => r.id == id);
    final r = _reviews[i];
    return _d(_reviews[i] = Review(id: r.id, guestName: r.guestName, stars: r.stars, text: r.text, photos: r.photos, ownerReply: reply));
  }
  @override
  Future<RepeatOffer> repeatOffer() => _d(_offer);
  @override
  Future<RepeatOffer> saveRepeatOffer(RepeatOffer o) => _d(_offer = o);
}

final experienceApiProvider = Provider<ExperienceApi>((_) => useRealApi ? HttpExperienceApi() : MockExperienceApi());
final priceProvider = FutureProvider((ref) => ref.watch(experienceApiProvider).price('p1'));
final policiesProvider = FutureProvider((ref) => ref.watch(experienceApiProvider).policies('p1'));
final locationProvider = FutureProvider((ref) => ref.watch(experienceApiProvider).location('p1'));
final videosProvider = FutureProvider((ref) => ref.watch(experienceApiProvider).videos('p1'));
final verificationProvider = FutureProvider((ref) => ref.watch(experienceApiProvider).verification());
final trustProvider = FutureProvider((ref) => ref.watch(experienceApiProvider).trustInputs());
final catalogProvider = FutureProvider((ref) => ref.watch(experienceApiProvider).catalog('p1'));
final ordersProvider = FutureProvider((ref) => ref.watch(experienceApiProvider).orders());
final guidebookProvider = FutureProvider((ref) => ref.watch(experienceApiProvider).guidebook('p1'));
final depositProvider = FutureProvider.family<DepositRefund, String>((ref, id) => ref.watch(experienceApiProvider).depositRefund(id));
final reviewsProvider = FutureProvider((ref) => ref.watch(experienceApiProvider).reviews());
final repeatOfferProvider = FutureProvider((ref) => ref.watch(experienceApiProvider).repeatOffer());
