import '../../leads/domain/lead.dart';

/// Listing completeness: each section filled earns points; drives portal ranking alongside Trusted Host.
class ListingSection {
  final String key, label, tip;
  final int points;
  final bool done;
  const ListingSection(this.key, this.label, this.points, this.done, this.tip);
}

int completeness(List<ListingSection> s) {
  final total = s.fold(0, (a, x) => a + x.points);
  return total == 0 ? 0 : (s.where((x) => x.done).fold(0, (a, x) => a + x.points) * 100 / total).round();
}

List<ListingSection> listingSections({required int photos, required bool hasVideo, required bool priceBreakdown, required bool policies,
        required bool location, required bool guidebook, required bool verified, required int reviews}) =>
    [
      ListingSection('photos', 'At least 15 photos', 20, photos >= 15, 'Add ${15 - photos} more photos: rooms, pool, food and views.'),
      ListingSection('video', 'Video tour', 15, hasVideo, 'Add a 60-second walkthrough video.'),
      ListingSection('price', 'All-inclusive price breakdown', 15, priceBreakdown, 'Show what the price includes.'),
      ListingSection('policies', 'House policies', 10, policies, 'Set pets, couples, groups and alcohol policies.'),
      ListingSection('location', 'Exact location and parking', 10, location, 'Drop the map pin and add landmarks.'),
      ListingSection('guidebook', 'Guidebook', 10, guidebook, 'Add Wi-Fi, rules and nearby places.'),
      ListingSection('verified', 'Verified badges', 10, verified, 'Finish property and owner verification.'),
      ListingSection('reviews', '5+ reviews', 10, reviews >= 5, 'Ask recent guests for reviews.'),
    ];

class SourceStat {
  final LeadSource source;
  final int leads, confirmed;
  const SourceStat(this.source, this.leads, this.confirmed);
  double get conversion => leads == 0 ? 0 : confirmed / leads;
}

/// Leads and conversion per source, best first.
List<SourceStat> sourceStats(List<Lead> leads) {
  final out = [
    for (final s in LeadSource.values)
      SourceStat(s, leads.where((l) => l.source == s).length, leads.where((l) => l.source == s && l.status == LeadStatus.confirmed).length),
  ].where((s) => s.leads > 0).toList()
    ..sort((a, b) => b.conversion.compareTo(a.conversion));
  return out;
}

/// Ready-to-share promotion text with the portal link (contact owner directly, no booking fee).
String promoText(String property, String slug, {String? offer}) =>
    'Stay at $property! ${offer == null ? '' : '$offer. '}See photos, prices and reviews: https://tripinstays.com/p/$slug\n'
    'Message the owner directly on WhatsApp. No booking fee.';
