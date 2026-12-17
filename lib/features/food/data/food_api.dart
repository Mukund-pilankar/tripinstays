import '../../../core/api/http_api.dart';
import '../../../core/api/live_records.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../experience/domain/experience.dart';
import '../domain/food.dart';

abstract class FoodApi {
  Future<List<MenuItem>> menu();
  Future<MenuItem> saveMenuItem(MenuItem m);
  Future<List<StockItem>> stock();
  Future<StockItem> saveStock(StockItem s);
}

class MockFoodApi implements FoodApi {
  final _menu = <MenuItem>[
    const MenuItem(id: 'f1', name: 'Poha', propertyId: 'p1', slot: MealSlot.breakfast, type: MealType.veg, priceInr: 80),
    const MenuItem(id: 'f2', name: 'Veg thali', propertyId: 'p1', slot: MealSlot.lunch, type: MealType.veg, priceInr: 300),
    const MenuItem(id: 'f3', name: 'Jain thali', propertyId: 'p1', slot: MealSlot.dinner, type: MealType.jain, priceInr: 320),
    const MenuItem(id: 'f4', name: 'Chicken curry', propertyId: 'p1', slot: MealSlot.dinner, type: MealType.nonVeg, priceInr: 450),
    const MenuItem(id: 'f5', name: 'Masala chai', propertyId: 'p1', slot: MealSlot.allDay, type: MealType.veg, priceInr: 40),
  ];
  final _stock = <StockItem>[
    const StockItem(id: 'k1', name: 'Extra mattress', propertyId: 'p1', qty: 4),
    const StockItem(id: 'k2', name: 'Birthday decoration kit', propertyId: 'p1', qty: 1),
    const StockItem(id: 'k3', name: 'Firewood bundle', propertyId: 'p1', qty: 6, lowAt: 3),
  ];
  @override
  Future<List<MenuItem>> menu() async => List.of(_menu);
  @override
  Future<MenuItem> saveMenuItem(MenuItem m) async {
    final i = _menu.indexWhere((x) => x.id == m.id);
    i < 0 ? _menu.add(m) : _menu[i] = m;
    return m;
  }
  @override
  Future<List<StockItem>> stock() async => List.of(_stock);
  @override
  Future<StockItem> saveStock(StockItem s) async {
    _stock[_stock.indexWhere((x) => x.id == s.id)] = s;
    return s;
  }
}

final foodApiProvider = Provider<FoodApi>((_) => useRealApi ? HttpFoodApi() : MockFoodApi());
final menuProvider = FutureProvider((ref) => ref.watch(foodApiProvider).menu());
final stockProvider = FutureProvider((ref) => ref.watch(foodApiProvider).stock());
