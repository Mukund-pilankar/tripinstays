import 'package:flutter_test/flutter_test.dart';
import 'package:tripinstays_owner/features/growth/domain/growth.dart';
import 'package:tripinstays_owner/features/leads/domain/lead.dart';

void main() {
  test('completeness', () {
    final all = listingSections(photos: 20, hasVideo: true, priceBreakdown: true, policies: true, location: true, guidebook: true, verified: true, reviews: 9);
    expect(completeness(all), 100);
    final some = listingSections(photos: 3, hasVideo: false, priceBreakdown: true, policies: true, location: false, guidebook: false, verified: false, reviews: 0);
    expect(completeness(some), 25);
    expect(some.first.tip, contains('12 more'));
  });
  test('source stats sorted by conversion', () {
    Lead l(LeadSource s, LeadStatus st) => Lead(id: 'x', name: 'n', phone: 'p', propertyId: 'p', source: s, status: st, createdAt: DateTime(2026));
    final st = sourceStats([l(LeadSource.portal, LeadStatus.fresh), l(LeadSource.portal, LeadStatus.confirmed), l(LeadSource.referral, LeadStatus.confirmed)]);
    expect(st.map((s) => s.source), [LeadSource.referral, LeadSource.portal]);
    expect(st.last.conversion, .5);
  });
  test('promo has no booking fee', () => expect(promoText('V', 'v'), contains('No booking fee')));
}
