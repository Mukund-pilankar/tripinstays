import 'package:flutter_test/flutter_test.dart';
import 'package:tripinstays_owner/features/experience/domain/experience.dart';

void main() {
  test('trusted host score', () {
    const perfect = TrustInputs(replyRate: 1, medianResponseMin: 10, rating: 5, reviewCount: 60, propertyVerified: true, ownerVerified: true, cancellationRate: 0);
    expect(trustScore(perfect), 100);
    expect(trustTips(perfect), isEmpty);
    const weak = TrustInputs(replyRate: .5, medianResponseMin: 240, rating: 3, reviewCount: 5, propertyVerified: false, ownerVerified: false, cancellationRate: .2);
    expect(trustScore(weak), 13 + 0 + 15 + 1 + 0 + 0);
    expect(trustTips(weak).length, 6);
  });
  test('badges, deposit, reviews, repeat flag, help link', () {
    expect(responseBadge(12), 'Usually replies within 15 min');
    const r = DepositRefund(deposit: 5000, deductions: [Deduction('a', 300), Deduction('b', 6000)]);
    expect(r.refundAmount, 0);
    expect(const Review(id: 'x', guestName: 'g', stars: 4).showGoogleLink, isTrue);
    expect(const Review(id: 'x', guestName: 'g', stars: 2).showGoogleLink, isFalse);
    expect(repeatFlag(2, DateTime(2026, 3, 4)), 'Stayed 2 times, last in March');
    expect(helpLink('+919800000010', 'B1'), 'https://wa.me/919800000010?text=Help%20needed%20-%20booking%20B1');
  });
  test('lead time and price', () {
    const i = CatalogItem(id: 'c', name: 'BBQ', category: 'bbq', priceInr: 2500, leadTimeHours: 24);
    final now = DateTime(2026, 12, 9, 10);
    expect(meetsLeadTime(i, now, DateTime(2026, 12, 10, 12)), isTrue);
    expect(meetsLeadTime(i, now, DateTime(2026, 12, 9, 20)), isFalse);
    expect(const PriceBreakdown(baseRate: 10000).allInclusive, 11200);
  });
}
