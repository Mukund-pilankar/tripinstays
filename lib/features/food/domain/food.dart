// Food and extras: menus, kitchen board and add-on stock. Guests pay the owner directly.
import '../../experience/domain/experience.dart';

enum MealSlot { breakfast, lunch, snacks, dinner, allDay }

class MenuItem {
  final String id, name, propertyId;
  final MealSlot slot;
  final MealType type;
  final int priceInr;
  final bool available;
  const MenuItem({required this.id, required this.name, required this.propertyId, required this.slot, required this.type, required this.priceInr, this.available = true});
  MenuItem toggled() => MenuItem(id: id, name: name, propertyId: propertyId, slot: slot, type: type, priceInr: priceInr, available: !available);
}

/// Stock for countable add-ons (mattresses, decoration kits, firewood bundles).
class StockItem {
  final String id, name, propertyId;
  final int qty, lowAt;
  const StockItem({required this.id, required this.name, required this.propertyId, required this.qty, this.lowAt = 2});
  bool get low => qty <= lowAt;
  StockItem adjust(int d) => StockItem(id: id, name: name, propertyId: propertyId, qty: (qty + d).clamp(0, 1 << 30), lowAt: lowAt);
}

/// Accepting an order reserves stock; returns null if not enough.
StockItem? reserve(StockItem s, int qty) => s.qty >= qty ? s.adjust(-qty) : null;

/// Kitchen prep list for a day: total quantity per item across accepted orders.
Map<String, int> prepList(List<OrderRequest> orders) {
  final out = <String, int>{};
  for (final o in orders.where((o) => o.status == RequestStatus.accepted && o.orderStatus != OrderStatus.served)) {
    out[o.itemName] = (out[o.itemName] ?? 0) + o.qty;
  }
  return out;
}

String menuShareText(String property, List<MenuItem> items) => [
      '$property menu (pay at property)',
      for (final s in MealSlot.values)
        if (items.any((i) => i.slot == s && i.available))
          '${s.name[0].toUpperCase()}${s.name.substring(1)}: ${items.where((i) => i.slot == s && i.available).map((i) => '${i.name} ₹${i.priceInr}${i.type == MealType.jain ? ' (Jain)' : i.type == MealType.nonVeg ? ' (non-veg)' : ''}').join(', ')}',
    ].join('\n');
