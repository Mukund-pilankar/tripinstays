/// Phase 2 add-on packages. Prices come from the API.
class AddOn {
  final String id, name; // engage, grow, managed
  final int monthlyPriceInr;
  final List<String> features;
  final int monthlyCredits;
  final DateTime? activeUntil;
  const AddOn({required this.id, required this.name, required this.monthlyPriceInr, required this.features, this.monthlyCredits = 0, this.activeUntil});
}

class AddOnIds {
  static const engage = 'engage', grow = 'grow', managed = 'managed';
  /// Higher tiers include lower ones.
  static const engageOrAbove = {engage, grow, managed};
  static const growOrAbove = {grow, managed};
}
