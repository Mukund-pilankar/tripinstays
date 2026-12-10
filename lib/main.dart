import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'app/router.dart';
import 'app/theme.dart';

void main() => runApp(const ProviderScope(child: OwnerApp()));

class OwnerApp extends ConsumerWidget {
  const OwnerApp({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => MaterialApp.router(
        title: 'TripInStays Owner',
        theme: buildTheme(),
        debugShowCheckedModeBanner: false,
        routerConfig: ref.watch(routerProvider),
      );
}
