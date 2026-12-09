import 'package:flutter_test/flutter_test.dart';
import 'package:tripinstays_owner/features/experience/domain/experience.dart';
import 'package:tripinstays_owner/features/food/domain/food.dart';

void main() {
  test('stock reserve and low flag', () {
    const s = StockItem(id: 'k', name: 'Mattress', propertyId: 'p', qty: 3);
    expect(reserve(s, 2)!.qty, 1);
    expect(reserve(s, 2)!.low, isTrue);
    expect(reserve(s, 4), isNull);
    expect(s.adjust(-10).qty, 0);
  });
  test('prep list sums accepted unserved orders', () {
    const o = OrderRequest(id: '1', bookingId: 'b', guestName: 'g', itemId: 'i', itemName: 'Thali', qty: 2, priceInr: 300, status: RequestStatus.accepted);
    final p = prepList([o, o, o.copyWith(status: RequestStatus.pending), o.copyWith(orderStatus: OrderStatus.served)]);
    expect(p, {'Thali': 4});
  });
  test('menu share text hides unavailable', () {
    const m = [
      MenuItem(id: '1', name: 'Poha', propertyId: 'p', slot: MealSlot.breakfast, type: MealType.veg, priceInr: 80),
      MenuItem(id: '2', name: 'Jain thali', propertyId: 'p', slot: MealSlot.dinner, type: MealType.jain, priceInr: 320),
      MenuItem(id: '3', name: 'Fish', propertyId: 'p', slot: MealSlot.dinner, type: MealType.nonVeg, priceInr: 500, available: false),
    ];
    final t = menuShareText('Villa', m);
    expect(t, contains('Jain thali ₹320 (Jain)'));
    expect(t, isNot(contains('Fish')));
  });
}
