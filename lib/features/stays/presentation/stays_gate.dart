import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/plans/plan_gating.dart';
import '../../../core/widgets/locked_feature.dart';

const staysGate = FeatureRequirement(minPlan: BasePlan.pro, title: 'Booking register is on Pro',
    benefit: 'Keep every direct booking, payment record, GST bill and guest ID in one place.');
const freeBookingsPerMonth = 5;

/// Free plans may add up to 5 bookings a month as a trial.
bool canAddBooking(Subscription s, int thisMonth) => staysGate.isMet(s) || thisMonth < freeBookingsPerMonth;

class ProOnly extends ConsumerWidget {
  final Widget child;
  const ProOnly({super.key, required this.child});
  @override
  Widget build(BuildContext context, WidgetRef ref) => LockedFeature(requirement: staysGate, child: child);
}
