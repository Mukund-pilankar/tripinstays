import 'package:tripinstays_owner/app/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/widgets/async_list.dart';
import '../../engagement/data/engagement_api.dart';
import '../data/experience_api.dart';
import '../domain/experience.dart';

/// 1. Price breakdown with guest preview.
class PriceBreakdownScreen extends StatelessWidget {
  const PriceBreakdownScreen({super.key});
  @override
  Widget build(BuildContext context) => AsyncScreen<PriceBreakdown>(
        title: 'Price breakdown',
        provider: priceProvider,
        builder: (context, ref, p) => ListView(padding: const EdgeInsets.all(12), children: [
          Text('Guest preview', style: Theme.of(context).textTheme.labelLarge),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('₹${p.allInclusive} per night, all inclusive', style: Theme.of(context).textTheme.titleLarge),
                Text('Base ₹${p.baseRate} + ${p.taxesPercent}% taxes · refundable deposit ₹${p.securityDeposit}'),
                const SizedBox(height: 8),
                Text('Included: ${p.included.map((i) => i.name).join(', ')}'),
                Text('Extra: ${p.extras.map((i) => '${humanize(i.name)} ₹${i.priceInr}').join(', ')}'),
                const Text('Pay the owner directly. TripInStays charges no commission.'),
              ]),
            ),
          ),
        ]),
      );
}

class PoliciesScreen extends StatelessWidget {
  const PoliciesScreen({super.key});
  @override
  Widget build(BuildContext context) => AsyncScreen<List<Policy>>(
        title: 'House policies',
        provider: policiesProvider,
        builder: (context, ref, ps) => ListView(children: [
          for (final p in ps)
            SwitchListTile(
              title: Text(p.label),
              subtitle: p.note.isEmpty ? null : Text(p.note),
              value: p.allowed,
              onChanged: (v) async {
                await ref.read(experienceApiProvider).savePolicy('p1', Policy(p.key, p.label, v, p.note));
                ref.invalidate(policiesProvider);
              },
            ),
        ]),
      );
}

class LocationScreen extends StatelessWidget {
  const LocationScreen({super.key});
  @override
  Widget build(BuildContext context) => AsyncScreen<LocationInfo>(
        title: 'Location and parking',
        provider: locationProvider,
        builder: (context, ref, l) => ListView(children: [
          ListTile(leading: const Icon(Icons.place), title: Text('Pin ${l.lat.toStringAsFixed(4)}, ${l.lng.toStringAsFixed(4)}'), subtitle: const Text('Drag the pin on the map to adjust')),
          ListTile(title: const Text('Directions'), subtitle: Text(l.landmarks)),
          ListTile(title: const Text('Parking'), subtitle: Text('${l.parkingType}, ${l.parkingCars} cars')),
          const ListTile(title: Text('Nearby (auto-calculated, editable)')),
          for (final n in l.nearby) ListTile(title: Text('${n.category}: ${humanize(n.name)}'), trailing: Text('${n.km} km')),
        ]),
      );
}

class VideoToursScreen extends StatelessWidget {
  const VideoToursScreen({super.key});
  @override
  Widget build(BuildContext context) => AsyncScreen<List<VideoTour>>(
        title: 'Video tours',
        provider: videosProvider,
        fab: Consumer(builder: (context, ref, _) => FloatingActionButton.extended(
              icon: const Icon(Icons.video_call),
              label: const Text('Add link'),
              onPressed: () async {
                final c = TextEditingController();
                final ok = await showDialog<bool>(context: context, builder: (d) => AlertDialog(
                      title: const Text('YouTube or Instagram link'),
                      content: TextField(controller: c),
                      actions: [FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Add'))],
                    ));
                if (ok != true) return;
                await ref.read(experienceApiProvider).addVideo('p1', VideoTour('Tour', c.text, ''));
                ref.invalidate(videosProvider);
              },
            )),
        builder: (context, ref, vs) => ListView(children: [
          const ListTile(title: Text('Uploads are compressed on the phone before upload and show progress.')),
          for (final v in vs) ListTile(leading: const Icon(Icons.play_circle), title: Text(v.title + (v.roomName == null ? '' : ' · ${v.roomName}')), subtitle: Text(v.url)),
        ]),
      );
}

/// 2. Badges and Trusted Host score.
class TrustScreen extends ConsumerWidget {
  const TrustScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ver = ref.watch(verificationProvider).valueOrNull;
    final score = ref.watch(responseScoreProvider).valueOrNull;
    return AsyncScreen<TrustInputs>(
      title: 'Trusted Host',
      provider: trustProvider,
      builder: (context, ref, t) => ListView(padding: const EdgeInsets.all(12), children: [
        Card(child: ListTile(title: Text('${trustScore(t)}/100', style: Theme.of(context).textTheme.headlineMedium), subtitle: const Text('Higher scores rank higher on tripinstays.com'))),
        for (final e in trustBreakdown(t).entries) ListTile(title: Text(e.key), trailing: Text('${e.value}')),
        const Divider(),
        Chip(avatar: const Icon(Icons.bolt), label: Text(responseBadge(score?.medianFirstResponse.inMinutes ?? t.medianResponseMin))),
        if (ver != null) ...[
          ListTile(title: const Text('Verified property'), trailing: Text(humanize(ver.property.name))),
          ListTile(title: const Text('Verified owner'), trailing: Text(humanize(ver.owner.name))),
          if (ver.missing.isNotEmpty) ListTile(title: const Text('Missing'), subtitle: Text(ver.missing.join(', '))),
          OutlinedButton(onPressed: () {}, child: const Text('Upload proof or request video call')),
        ],
        const Divider(),
        const Text('Tips'),
        for (final tip in trustTips(t)) ListTile(leading: const Icon(Icons.lightbulb_outline), title: Text(tip)),
      ]),
    );
  }
}
