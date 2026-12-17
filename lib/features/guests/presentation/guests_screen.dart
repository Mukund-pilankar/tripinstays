import 'package:tripinstays_owner/app/theme.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/api/api_service.dart';
import '../../../core/widgets/async_list.dart';
import '../../phase2_providers.dart';
import '../domain/guest.dart';

class GuestsScreen extends StatelessWidget {
  const GuestsScreen({super.key});
  @override
  Widget build(BuildContext context) => AsyncScreen<List<Guest>>(
        title: 'Guests',
        provider: guestsProvider,
        builder: (context, ref, gs) => ListView(children: [
          ListTile(leading: const Icon(Icons.merge), title: const Text('Merge duplicates'), onTap: () => context.push('/guests/merge')),
          for (final g in gs)
            SwitchListTile(
              title: Text(humanize(g.name)),
              subtitle: Text('${g.phone} · ${g.lifetimeStays} stays · ₹${g.lifetimeValueInr} recorded'),
              secondary: const Icon(Icons.person),
              value: g.marketingOptIn,
              onChanged: (v) async {
                await ref.read(apiProvider).setOptIn(g.id, v, 'owner_manual');
                ref.invalidate(guestsProvider);
              },
            ),
        ]),
      );
}

class MergeGuestsScreen extends StatelessWidget {
  const MergeGuestsScreen({super.key});
  @override
  Widget build(BuildContext context) => AsyncScreen<List<Guest>>(
        title: 'Merge duplicates',
        provider: guestsProvider,
        builder: (context, ref, gs) {
          final byPhone = <String, List<Guest>>{};
          for (final g in gs) {
            byPhone.putIfAbsent(g.phone, () => []).add(g);
          }
          final dups = byPhone.values.where((l) => l.length > 1).toList();
          if (dups.isEmpty) return const Center(child: Text('No duplicates found'));
          return ListView(children: [
            for (final d in dups)
              ListTile(
                title: Text(d.map((g) => g.name).join(' + ')),
                subtitle: Text(d.first.phone),
                trailing: TextButton(
                  child: const Text('Merge'),
                  onPressed: () async {
                    for (final x in d.skip(1)) {
                      await ref.read(apiProvider).mergeGuests(d.first.id, x.id);
                    }
                    ref.invalidate(guestsProvider);
                  },
                ),
              ),
          ]);
        },
      );
}
