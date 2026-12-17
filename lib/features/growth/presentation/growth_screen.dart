import 'package:tripinstays_owner/app/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../experience/data/experience_api.dart';
import '../../experience/domain/experience.dart';
import '../../leads/presentation/leads_providers.dart';
import '../domain/growth.dart';

class GrowthScreen extends ConsumerWidget {
  const GrowthScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final leads = ref.watch(leadsProvider).valueOrNull ?? [];
    final ver = ref.watch(verificationProvider).valueOrNull;
    final reviews = ref.watch(reviewsProvider).valueOrNull ?? [];
    final videos = ref.watch(videosProvider).valueOrNull ?? [];
    final secs = listingSections(photos: 11, hasVideo: videos.isNotEmpty, priceBreakdown: ref.watch(priceProvider).hasValue,
        policies: ref.watch(policiesProvider).hasValue, location: ref.watch(locationProvider).hasValue, guidebook: ref.watch(guidebookProvider).hasValue,
        verified: ver?.property == VerificationStatus.verified && ver?.owner == VerificationStatus.verified, reviews: reviews.length);
    final promo = promoText('Lonavala Villa', 'lonavala-villa', offer: '10% off weekday stays');
    return Scaffold(
      appBar: AppBar(title: const Text('Grow your bookings')),
      body: ListView(padding: const EdgeInsets.all(12), children: [
        Card(child: ListTile(title: Text('Listing ${completeness(secs)}% complete', style: Theme.of(context).textTheme.titleLarge), subtitle: const Text('Complete listings rank higher and get more enquiries'))),
        for (final s in secs) ListTile(leading: Icon(s.done ? Icons.check_circle : Icons.radio_button_unchecked), title: Text('${s.label} (+${s.points})'), subtitle: s.done ? null : Text(s.tip)),
        const Divider(),
        Text('Where your bookings come from', style: Theme.of(context).textTheme.titleMedium),
        for (final s in sourceStats(leads)) ListTile(title: Text(humanize(s.source.name)), subtitle: Text('${s.leads} leads · ${s.confirmed} confirmed'), trailing: Text('${(s.conversion * 100).round()}%')),
        const Divider(),
        Text('Promotion kit', style: Theme.of(context).textTheme.titleMedium),
        ListTile(title: Text(promo), trailing: IconButton(icon: const Icon(Icons.copy), onPressed: () {
          Clipboard.setData(ClipboardData(text: promo));
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Copied for WhatsApp status or Instagram')));
        })),
        const ListTile(leading: Icon(Icons.qr_code_2), title: Text('QR poster for your gate and local shops'), subtitle: Text('https://tripinstays.com/p/lonavala-villa/poster.pdf')),
      ]),
    );
  }
}
