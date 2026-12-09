import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/api/api_service.dart';
import '../../../core/widgets/async_list.dart';
import '../../phase2_providers.dart';
import '../domain/credits.dart';

class CreditsScreen extends StatelessWidget {
  const CreditsScreen({super.key});
  @override
  Widget build(BuildContext context) => AsyncScreen<CreditWallet>(
        title: 'Message credits',
        provider: walletProvider,
        builder: (context, ref, w) {
          final packs = ref.watch(creditPacksProvider).valueOrNull ?? [];
          return ListView(padding: const EdgeInsets.all(12), children: [
            Card(child: ListTile(title: Text('${w.balance} credits'), subtitle: const Text('Marketing messages use credits'))),
            Text('Buy credits', style: Theme.of(context).textTheme.titleMedium),
            for (final p in packs)
              ListTile(
                title: Text('${p.credits} credits'),
                trailing: OutlinedButton(
                  child: Text('₹${p.priceInr}'),
                  onPressed: () async {
                    final link = await ref.read(apiProvider).purchaseLink(creditPackId: p.id);
                    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Pay via $link')));
                  },
                ),
              ),
            Text('History', style: Theme.of(context).textTheme.titleMedium),
            for (final t in w.history)
              ListTile(dense: true, title: Text(t.note), subtitle: Text(DateFormat.yMMMd().format(t.at)), trailing: Text('${t.delta > 0 ? '+' : ''}${t.delta}')),
          ]);
        },
      );
}

/// Shows estimated cost before a bulk send; returns false if the owner cancels or balance is too low.
Future<bool> confirmBulkSend(BuildContext context, CreditWallet w, int estimate) async {
  final ok = canAfford(w, estimate);
  return await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Send campaign?'),
          content: Text(ok ? 'This uses about $estimate credits. Balance: ${w.balance}.' : 'Needs $estimate credits but you have ${w.balance}. Buy credits first.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
            if (ok) FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Send')),
          ],
        ),
      ) ??
      false;
}
