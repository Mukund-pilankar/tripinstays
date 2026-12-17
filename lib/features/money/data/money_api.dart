import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/api/http_api.dart';
import '../../stays/data/stays_api.dart';
import '../../stays/domain/stays.dart';
import '../domain/money.dart';

abstract class MoneyApi {
  Future<List<Expense>> expenses();
  Future<Expense> addExpense(Expense e);
  Future<List<Payout>> payouts();
  Future<Payout> savePayout(Payout p);
}

class MockMoneyApi implements MoneyApi {
  static final _n = DateTime.now();
  static DateTime _d(int day) => DateTime(_n.year, _n.month, day.clamp(1, 28));
  Future<T> _r<T>(T v) => Future.delayed(const Duration(milliseconds: 100), () => v);
  final _ex = <Expense>[
    Expense(id: 'e1', propertyId: 'p1', category: ExpenseCategory.groceries, amount: 4200, date: _d(2), note: 'Weekly ration', mode: 'upi', receiptPhotoUrl: 'r1.jpg'),
    Expense(id: 'e2', propertyId: 'p1', category: ExpenseCategory.utilities, amount: 3100, date: _d(5), note: 'Electricity'),
    Expense(id: 'e3', propertyId: 'p2', category: ExpenseCategory.maintenance, amount: 1800, date: _d(6), note: 'Pool pump repair'),
  ];
  final _po = <Payout>[
    Payout(id: 'po1', payee: 'Santosh', role: PayeeRole.caretaker, propertyId: 'p1', amount: 15000, date: _d(1), paid: true),
    Payout(id: 'po2', payee: 'Lata', role: PayeeRole.cook, propertyId: 'p1', amount: 9000, date: _d(1)),
  ];
  @override
  Future<List<Expense>> expenses() => _r(List.of(_ex));
  @override
  Future<Expense> addExpense(Expense e) => _r(e..let(_ex.add));
  @override
  Future<List<Payout>> payouts() => _r(List.of(_po));
  @override
  Future<Payout> savePayout(Payout p) {
    final i = _po.indexWhere((x) => x.id == p.id);
    i < 0 ? _po.add(p) : _po[i] = p;
    return _r(p);
  }
}

extension _Let<T> on T {
  T let(void Function(T) f) {
    f(this);
    return this;
  }
}

class HttpMoneyApi extends MockMoneyApi {
  final _payouts = <Payout>[];
  @override
  Future<List<Payout>> payouts() async => List.of(_payouts); // staff payouts are not on the server yet; no sample data in live mode
  @override
  Future<Payout> savePayout(Payout p) async {
    _payouts.removeWhere((x) => x.id == p.id);
    _payouts.add(p);
    return p;
  }
  @override
  Future<List<Expense>> expenses() async => [
        for (final e in await Http.call('GET', '/expenses') as List)
          Expense(id: '${e['id']}', propertyId: '${e['property_id'] ?? ''}', category: ExpenseCategory.values.where((c) => c.name == '${e['category']}'.toLowerCase()).firstOrNull ?? ExpenseCategory.other,
              amount: num0(e['amount']), date: DateTime.parse(e['date']), note: e['note'] ?? ''),
      ];
  @override
  Future<Expense> addExpense(Expense e) async {
    await Http.call('POST', '/expenses', {'propertyId': e.propertyId, 'category': e.category.name, 'amount': e.amount, 'date': e.date.toIso8601String().substring(0, 10), 'mode': e.mode, 'note': e.note});
    return e;
  }
}

final moneyApiProvider = Provider<MoneyApi>((_) => useRealApi ? HttpMoneyApi() : MockMoneyApi());
final expensesProvider = FutureProvider((ref) => ref.watch(moneyApiProvider).expenses());
final payoutsProvider = FutureProvider((ref) => ref.watch(moneyApiProvider).payouts());

/// Recorded booking revenue for a month (optionally one property), from the booking register.
final revenueProvider = FutureProvider.family<int, (DateTime, String?)>((ref, k) async {
  final bs = await ref.watch(bookingsProvider.future);
  return bs
      .where((b) => b.status != BookingStatus.cancelled && b.status != BookingStatus.noShow)
      .where((b) => b.checkIn.year == k.$1.year && b.checkIn.month == k.$1.month && (k.$2 == null || b.propertyId == k.$2))
      .fold<int>(0, (s, b) => s + b.total);
});
