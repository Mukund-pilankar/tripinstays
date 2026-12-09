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
              error: (e, _) => Center(child: Text('$e')),
              data: (v) => builder(context, ref, v),
            ),
      );
}
