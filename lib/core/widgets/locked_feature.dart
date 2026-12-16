import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../plans/plan_gating.dart';

/// Shows [child] when the requirement is met, otherwise explains the benefit and links to plans.
class LockedFeature extends ConsumerWidget {
  final FeatureRequirement requirement;
  final Widget child;
  const LockedFeature({super.key, required this.requirement, required this.child});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (requirement.isMet(ref.watch(subscriptionProvider))) return child;
    return Scaffold(
      appBar: AppBar(),
      body: Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.lock_outline, size: 48),
          const SizedBox(height: 12),
          Text(requirement.title, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          Text(requirement.benefit, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyLarge),
          const SizedBox(height: 16),
          FilledButton(onPressed: () => context.push('/plans'), child: const Text('See plans')),
        ]),
      ),
    ),
    );
  }
}
