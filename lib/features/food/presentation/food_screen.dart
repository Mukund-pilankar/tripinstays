import 'package:tripinstays_owner/app/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../experience/data/experience_api.dart';
import '../data/food_api.dart';
import '../domain/food.dart';

/// Menu, kitchen prep board and add-on stock in one place.
class FoodScreen extends ConsumerWidget {
  const FoodScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final menu = ref.watch(menuProvider).valueOrNull ?? [];
    final stock = ref.watch(stockProvider).valueOrNull ?? [];
    final orders = ref.watch(ordersProvider).valueOrNull ?? [];
    final prep = prepList(orders);
    final api = ref.read(foodApiProvider);
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(title: const Text('Food and extras'), bottom: const TabBar(tabs: [Tab(text: 'Menu'), Tab(text: 'Kitchen'), Tab(text: 'Stock')])),
        body: TabBarView(children: [
          ListView(children: [
            ListTile(
              leading: const Icon(Icons.share),
              title: const Text('Share menu on WhatsApp'),
              onTap: () {
                Clipboard.setData(ClipboardData(text: menuShareText('Lonavala Villa', menu)));
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Menu text copied')));
              },
            ),
            for (final m in menu)
              SwitchListTile(
                title: Text('${humanize(m.name)} · ₹${m.priceInr}'),
                subtitle: Text('${humanize(m.slot.name)} · ${humanize(m.type.name)}'),
                value: m.available,
                onChanged: (_) async {
                  await api.saveMenuItem(m.toggled());
                  ref.invalidate(menuProvider);
                },
              ),
          ]),
          ListView(children: [
            const ListTile(title: Text('To prepare'), subtitle: Text('Accepted orders not yet served')),
            for (final e in prep.entries) ListTile(title: Text(e.key), trailing: Text('× ${e.value}')),
            if (prep.isEmpty) const ListTile(title: Text('Nothing pending')),
            const ListTile(title: Text('Update order status in Requests and orders.')),
          ]),
          ListView(children: [
            for (final s in stock)
              ListTile(
                leading: Icon(s.low ? Icons.warning_amber : Icons.inventory_2, color: s.low ? Colors.orange : null),
                title: Text(humanize(s.name)),
                subtitle: Text(s.low ? 'Low stock' : 'In stock'),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  IconButton(icon: const Icon(Icons.remove), onPressed: () async { await api.saveStock(s.adjust(-1)); ref.invalidate(stockProvider); }),
                  Text('${s.qty}'),
                  IconButton(icon: const Icon(Icons.add), onPressed: () async { await api.saveStock(s.adjust(1)); ref.invalidate(stockProvider); }),
                ]),
              ),
          ]),
        ]),
      ),
    );
  }
}
