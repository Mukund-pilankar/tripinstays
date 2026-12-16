import 'package:flutter_riverpod/flutter_riverpod.dart';

enum BasePlan { free, pro, business }

class Subscription {
  final BasePlan plan;
  final Set<String> addOns; // Phase 2: engage, grow, managed
  const Subscription(this.plan, [this.addOns = const {}]);
}

/// A feature can require a minimum base plan AND/OR any one of a set of add-ons.
class FeatureRequirement {
  final BasePlan minPlan;
  final Set<String> anyAddOn;
  final String title, benefit;
  const FeatureRequirement({this.minPlan = BasePlan.free, this.anyAddOn = const {}, required this.title, required this.benefit});

  bool isMet(Subscription s) =>
      s.plan.index >= minPlan.index && (anyAddOn.isEmpty || anyAddOn.any(s.addOns.contains));
}

// Demo account: Business plan with Managed (all features visible). Real plan comes from the API.
final subscriptionProvider = StateProvider<Subscription>((_) => const Subscription(BasePlan.business, {'managed'}));
