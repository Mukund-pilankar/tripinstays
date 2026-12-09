import 'package:flutter_test/flutter_test.dart';
import 'package:tripinstays_owner/features/money/domain/money.dart';

void main() {
  final m = DateTime(2026, 12);
  final ex = [
    Expense(id: '1', propertyId: 'p1', category: ExpenseCategory.groceries, amount: 1000, date: DateTime(2026, 12, 2)),
    Expense(id: '2', propertyId: 'p1', category: ExpenseCategory.groceries, amount: 500, date: DateTime(2026, 12, 9), note: 'a "b"'),
    Expense(id: '3', propertyId: 'p2', category: ExpenseCategory.utilities, amount: 700, date: DateTime(2026, 12, 3)),
    Expense(id: '4', propertyId: 'p1', category: ExpenseCategory.rent, amount: 9999, date: DateTime(2026, 11, 3)),
  ];
  final po = [
    Payout(id: 'a', payee: 'S', role: PayeeRole.caretaker, propertyId: 'p1', amount: 3000, date: DateTime(2026, 12, 1), paid: true),
    Payout(id: 'b', payee: 'L', role: PayeeRole.cook, propertyId: 'p1', amount: 2000, date: DateTime(2026, 12, 1)),
  ];
  test('profit per property and month', () {
    final p = pnl(month: m, propertyId: 'p1', revenue: 10000, expenses: ex, payouts: po);
    expect([p.expenses, p.payouts, p.profit], [1500, 3000, 5500]);
    expect(p.byCategory[ExpenseCategory.groceries], 1500);
    expect(pnl(month: m, revenue: 0, expenses: ex, payouts: po).expenses, 2200);
    expect(po[1].markPaid().paid, isTrue);
  });
  test('csv escapes quotes', () => expect(expensesCsv(ex), contains('"a ""b"""')));
}
