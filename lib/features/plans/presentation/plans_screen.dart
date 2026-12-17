import 'package:tripinstays_owner/app/theme.dart';
import 'package:flutter/material.dart';
import '../../../core/api/api_service.dart';
import '../../../core/api/http_api.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/widgets/async_list.dart';
import '../../phase2_providers.dart';
import '../domain/add_on.dart';

/// Base plans plus Phase 2 add-ons with a comparison table. Prices come from the API.
class PlansScreen extends StatelessWidget {
  const PlansScreen({super.key});
  @override
  Widget build(BuildContext context) => AsyncScreen<List<AddOn>>(
        title: 'Plans and add-ons',
        provider: addOnsProvider,
        builder: (context, ref, addOns) {
          final allFeatures = {for (final a in addOns) ...a.features}.toList();
          return ListView(padding: const EdgeInsets.all(12), children: [
            if (useRealApi)
              FutureBuilder<PlanStatus>(
                future: PlanStatus.load(),
                builder: (context, snap) {
                  final st = snap.data;
                  return BrandCard(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('TripInStays Premium', style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: 4),
                      Text(st == null ? 'Checking…' : st.premium ? 'Active until ${st.expires == null ? '' : DateFormat('d MMM yyyy').format(st.expires!)}' : 'Not active. Premium listings rank higher and get more enquiries.'),
                      const SizedBox(height: 8),
                      if (st != null)
                        OutlinedButton(onPressed: () => launchUrl(Uri.parse(st.manageUrl), mode: LaunchMode.externalApplication), child: Text(st.premium ? 'Manage or renew' : 'Get Premium')),
                    ]),
                  );
                },
              )
            else ...[
              Text('Base plans', style: Theme.of(context).textTheme.titleMedium),
              const ListTile(title: Text('Free'), subtitle: Text('1 property, leads CRM')),
              const ListTile(title: Text('Pro'), subtitle: Text('WhatsApp inbox, quick replies, calendar')),
              const ListTile(title: Text('Business'), subtitle: Text('Up to 5 numbers, team inbox, Premium Showcase')),
            ],
            const SizedBox(height: 12),
            Text('Guest Engagement add-ons', style: Theme.of(context).textTheme.titleMedium),
            for (final a in addOns)
              Card(
                child: ListTile(
                  title: Text('${humanize(a.name)} · ₹${a.monthlyPriceInr}/month'),
                  subtitle: Text([if (a.activeUntil != null) 'Active until ${DateFormat('d MMM').format(a.activeUntil!)}', a.features.join(' · ')].join('\n')),
                  trailing: FilledButton(
                    onPressed: () async {
                      final m = ScaffoldMessenger.of(context);
                      try {
                        final link = await ref.read(apiProvider).purchaseLink(addOnId: a.id);
                        if (link.startsWith('http')) {
                          await launchUrl(Uri.parse(link), mode: LaunchMode.externalApplication);
                        } else {
                          m.showSnackBar(SnackBar(content: Text('Pay via $link')));
                        }
                        ref.invalidate(addOnsProvider);
                      } catch (e) {
                        m.showSnackBar(SnackBar(content: Text('$e')));
                      }
                    },
                    child: Text(a.activeUntil != null ? 'Extend' : 'Buy'),
                  ),
                ),
              ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                columns: [const DataColumn(label: Text('Feature')), for (final a in addOns) DataColumn(label: Text(humanize(a.name)))],
                rows: [
                  for (final f in allFeatures)
                    DataRow(cells: [
                      DataCell(Text(f)),
                      for (var i = 0; i < addOns.length; i++)
                        DataCell(Icon(addOns.take(i + 1).any((a) => a.features.contains(f)) ? Icons.check : Icons.remove)),
                    ]),
                ],
              ),
            ),
            const Padding(padding: EdgeInsets.all(8), child: Text('TripInStays never takes bookings, guest payments or commission.')),
          ]);
        },
      );
}
