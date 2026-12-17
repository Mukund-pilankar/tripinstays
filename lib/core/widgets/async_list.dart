import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Scaffold + loading/error handling for a list screen.
class AsyncScreen<T> extends ConsumerWidget {
  final String title;
  final ProviderListenable<AsyncValue<T>> provider;
  final Widget Function(BuildContext, WidgetRef, T) builder;
  final Widget? fab;
  const AsyncScreen({super.key, required this.title, required this.provider, required this.builder, this.fab});
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        appBar: AppBar(title: Text(title)),
        floatingActionButton: fab,
        body: ref.watch(provider).when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => EmptyState(icon: Icons.cloud_off, title: 'Could not load $title', body: '$e', action: TextButton(onPressed: () => ref.invalidate(provider as ProviderOrFamily), child: const Text('Try again'))),
              data: (v) => v is List && v.isEmpty ? EmptyState(icon: Icons.inbox_outlined, title: 'Nothing in $title yet', body: 'New items will show here.') : builder(context, ref, v),
            ),
      );
}

/// Friendly placeholder for empty lists and load errors.
class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String body;
  final Widget? action;
  const EmptyState({super.key, required this.icon, required this.title, this.body = '', this.action});
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          CircleAvatar(radius: 34, backgroundColor: t.colorScheme.primary.withValues(alpha: .08), child: Icon(icon, size: 34, color: t.colorScheme.primary)),
          const SizedBox(height: 16),
          Text(title, style: t.textTheme.titleMedium, textAlign: TextAlign.center),
          if (body.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(body, style: t.textTheme.bodyMedium?.copyWith(color: t.hintColor), textAlign: TextAlign.center)),
          if (action != null) Padding(padding: const EdgeInsets.only(top: 12), child: action!),
        ]),
      ),
    );
  }
}
