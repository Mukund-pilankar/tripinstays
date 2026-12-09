import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'app/router.dart';

void main() => runApp(const ProviderScope(child: OwnerApp()));

class OwnerApp extends ConsumerWidget {
  const OwnerApp({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => MaterialApp.router(
        title: 'TripInStays Owner',
        theme: ThemeData(colorSchemeSeed: const Color(0xFF0E7C66), useMaterial3: true),
        routerConfig: ref.watch(routerProvider),
      );
}
