import 'package:tripinstays_owner/app/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/widgets/async_list.dart';
import '../data/experience_api.dart';
import '../domain/experience.dart';

/// 3. Add-on and food catalog.
class CatalogScreen extends StatelessWidget {
  const CatalogScreen({super.key});
  @override
  Widget build(BuildContext context) => AsyncScreen<List<CatalogItem>>(
        title: 'Add-ons and food',
        provider: catalogProvider,
        builder: (context, ref, xs) => ListView(children: [
          const ListTile(title: Text('Guests request these; they pay you directly at the property.')),
          for (final i in xs)
            ListTile(
              title: Text('${humanize(i.name)}${i.mealType == null ? '' : ' (${i.mealType!.name})'}'),
              subtitle: Text('${i.category} · ${i.leadTimeHours}h notice'),
              trailing: Text('₹${i.priceInr}'),
            ),
        ]),
      );
}

/// 3 + 5. Pre-order requests and live in-stay orders.
class OrdersScreen extends StatelessWidget {
  const OrdersScreen({super.key});
  @override
  Widget build(BuildContext context) => AsyncScreen<List<OrderRequest>>(
        title: 'Requests and orders',
        provider: ordersProvider,
        builder: (context, ref, os) {
          Future<void> upd(OrderRequest o) async {
            await ref.read(experienceApiProvider).updateOrder(o);
            ref.invalidate(ordersProvider);
          }
          return ListView(children: [
            const ListTile(title: Text('Pre-order requests')),
            for (final o in os.where((o) => !o.inStay))
              ListTile(
                title: Text('${o.guestName}: ${o.qty} × ${o.itemName}'),
                subtitle: Text('₹${o.total} · ${humanize(o.status.name)} · added to booking when accepted'),
                trailing: o.status != RequestStatus.pending
                    ? null
                    : Wrap(children: [
                        IconButton(icon: const Icon(Icons.check), onPressed: () => upd(o.copyWith(status: RequestStatus.accepted))),
                        IconButton(icon: const Icon(Icons.close), onPressed: () => upd(o.copyWith(status: RequestStatus.declined))),
                      ]),
              ),
            const ListTile(title: Text('In-stay orders (live)')),
            for (final o in os.where((o) => o.inStay))
              ListTile(
                title: Text('${o.guestName}: ${o.qty} × ${o.itemName}'),
                subtitle: Text('₹${o.total} added to extra charges'),
                trailing: DropdownButton<OrderStatus>(
                  value: o.orderStatus,
                  items: [for (final s in OrderStatus.values) DropdownMenuItem(value: s, child: Text(humanize(s.name)))],
                  onChanged: (s) => upd(o.copyWith(orderStatus: s)),
                ),
              ),
          ]);
        },
      );
}

/// 4 + 5. Guidebook, emergency info and QR poster.
class GuidebookScreen extends StatelessWidget {
  const GuidebookScreen({super.key});
  @override
  Widget build(BuildContext context) => AsyncScreen<Guidebook>(
        title: 'Guidebook',
        provider: guidebookProvider,
        builder: (context, ref, g) => ListView(padding: const EdgeInsets.all(12), children: [
          ListTile(leading: const Icon(Icons.wifi), title: Text(g.wifiName), subtitle: Text('Password: ${g.wifiPassword}')),
          ListTile(title: const Text('House rules'), subtitle: Text(g.houseRules)),
          for (final h in g.howTos.entries) ListTile(title: Text('How to: ${h.key}'), subtitle: Text(h.value)),
          ListTile(title: const Text('Check-out'), subtitle: Text(g.checkoutSteps)),
          for (final p in g.eatVisit) ListTile(title: Text('${p.category}: ${humanize(p.name)}'), trailing: Text('${p.km} km')),
          const Divider(),
          Text('Emergency and safety', style: Theme.of(context).textTheme.titleMedium),
          for (final e in g.emergency.entries) ListTile(leading: const Icon(Icons.emergency), title: Text(e.key), subtitle: Text(e.value)),
          const Divider(),
          ListTile(leading: const Icon(Icons.link), title: const Text('Shareable link'), subtitle: Text(g.link)),
          ListTile(leading: const Icon(Icons.qr_code_2), title: const Text('QR poster PDF'), subtitle: Text('${g.link}/poster.pdf')),
          ListTile(leading: const Icon(Icons.support_agent), title: const Text('"Need help" link on the guest page'), subtitle: Text(helpLink('+919800000010', 'B1'))),
        ]),
      );
}

/// 6. Deposit refund with photo proof.
class DepositRefundScreen extends ConsumerWidget {
  final String bookingId;
  const DepositRefundScreen({super.key, required this.bookingId});
  @override
  Widget build(BuildContext context, WidgetRef ref) => AsyncScreen<DepositRefund>(
        title: 'Deposit refund',
        provider: depositProvider(bookingId),
        builder: (context, ref, r) => ListView(padding: const EdgeInsets.all(12), children: [
          Text('Deposit ₹${r.deposit} · refund ₹${r.refundAmount}', style: Theme.of(context).textTheme.titleLarge),
          Text('Check-in photos: ${r.checkInPhotos.length} · check-out photos: ${r.checkOutPhotos.length}'),
          for (final d in r.deductions) ListTile(title: Text(d.reason), trailing: Text('-₹${d.amount}'), subtitle: Text('${d.photos.length} photos')),
          OutlinedButton.icon(
            icon: const Icon(Icons.add_a_photo),
            label: const Text('Add deduction with photo'),
            onPressed: () async {
              await ref.read(experienceApiProvider).saveDepositRefund(bookingId, DepositRefund(deposit: r.deposit, checkInPhotos: r.checkInPhotos,
                  checkOutPhotos: [...r.checkOutPhotos, 'out.jpg'], deductions: [...r.deductions, const Deduction('Broken glass', 300, ['glass.jpg'])]));
              ref.invalidate(depositProvider(bookingId));
            },
          ),
          FilledButton(
            onPressed: r.refundedAt != null
                ? null
                : () async {
                    await ref.read(experienceApiProvider).saveDepositRefund(bookingId, DepositRefund(deposit: r.deposit, deductions: r.deductions,
                        checkInPhotos: r.checkInPhotos, checkOutPhotos: r.checkOutPhotos, mode: 'upi', refundedAt: DateTime.now()));
                    ref.invalidate(depositProvider(bookingId));
                  },
            child: Text(r.refundedAt == null ? 'Record refund and send summary on WhatsApp' : 'Refunded ${DateFormat.yMMMd().format(r.refundedAt!)}'),
          ),
          const Text('Recorded by you, refunded directly.'),
        ]),
      );
}

/// 6. Reviews with owner replies. Low ratings are never hidden.
class ReviewsScreen extends StatelessWidget {
  const ReviewsScreen({super.key});
  @override
  Widget build(BuildContext context) => AsyncScreen<List<Review>>(
        title: 'Reviews',
        provider: reviewsProvider,
        builder: (context, ref, rs) => ListView(children: [
          const ListTile(title: Text('All reviews show on the portal. 4–5 star guests also get your Google review link.')),
          for (final r in rs)
            ListTile(
              title: Text('${'★' * r.stars}${'☆' * (5 - r.stars)} ${r.guestName}'),
              subtitle: Text('${r.text}${r.ownerReply == null ? '' : '\nYou: ${r.ownerReply}'}'),
              trailing: r.ownerReply != null
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.reply),
                      onPressed: () async {
                        await ref.read(experienceApiProvider).replyReview(r.id, 'Thank you for your feedback, ${r.guestName}!');
                        ref.invalidate(reviewsProvider);
                      }),
            ),
        ]),
      );
}

/// 7. Repeat-guest offer.
class RepeatOfferScreen extends StatelessWidget {
  const RepeatOfferScreen({super.key});
  @override
  Widget build(BuildContext context) => AsyncScreen<RepeatOffer>(
        title: 'Repeat-guest offer',
        provider: repeatOfferProvider,
        builder: (context, ref, o) => ListView(children: [
          SwitchListTile(
            title: Text(o.text),
            subtitle: Text('Valid until ${DateFormat.yMMMd().format(o.validUntil)} · added to auto-replies for returning guests'),
            value: o.enabled,
            onChanged: (v) async {
              await ref.read(experienceApiProvider).saveRepeatOffer(RepeatOffer(o.text, o.validUntil, v));
              ref.invalidate(repeatOfferProvider);
            },
          ),
        ]),
      );
}
