import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/api/api_service.dart';
import '../domain/whatsapp.dart';
import 'wa_providers.dart';

/// Connect 2–5 WhatsApp Business numbers via Meta Embedded Signup (coexistence).
class NumbersScreen extends ConsumerWidget {
  const NumbersScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nums = ref.watch(waNumbersProvider).valueOrNull ?? [];
    return Scaffold(
      appBar: AppBar(title: const Text('WhatsApp numbers')),
      floatingActionButton: nums.length >= maxNumbersPerOwner
          ? null
          : FloatingActionButton.extended(
              icon: const Icon(Icons.add),
              label: const Text('Connect number'),
              // Real flow: open Meta Embedded Signup in a webview, receive the code, send to backend.
              onPressed: () async {
                await ref.read(apiProvider).connectWaNumber('mock_code');
                ref.invalidate(waNumbersProvider);
              },
            ),
      body: ListView(children: [
        for (final n in nums)
          ListTile(
            leading: const Icon(Icons.phone_android),
            title: Text('${n.label} · ${n.displayPhone}'),
            subtitle: Text('Quality ${n.quality}${n.coexistence ? ' · Business app coexistence on' : ''}'),
          ),
        Padding(padding: const EdgeInsets.all(16), child: Text('${nums.length} of $maxNumbersPerOwner numbers connected')),
      ]),
    );
  }
}
