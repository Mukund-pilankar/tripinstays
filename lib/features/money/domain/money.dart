// Money and expenses: records only. Nothing is paid through TripInStays.

enum ExpenseCategory { groceries, utilities, maintenance, cleaning, laundry, salaries, commissionsToAgents, marketing, taxes, rent, other }

class Expense {
  final String id, propertyId, note;
  final ExpenseCategory category;
  final int amount;
  final DateTime date;
  final String mode; // cash, upi, bank, card
  final String? receiptPhotoUrl;
  const Expense({required this.id, required this.propertyId, required this.category, required this.amount, required this.date,
      this.note = '', this.mode = 'cash', this.receiptPhotoUrl});
}

enum PayeeRole { caretaker, cook, cleaner, manager, other }

/// Salary or per-stay payout the owner pays a caretaker/staff directly; recorded here.
class Payout {
  final String id, payee, propertyId, note;
  final PayeeRole role;
  final int amount;
  final DateTime date;
  final bool paid;
  const Payout({required this.id, required this.payee, required this.role, required this.propertyId, required this.amount,
      required this.date, this.paid = false, this.note = ''});
  Payout markPaid() => Payout(id: id, payee: payee, role: role, propertyId: propertyId, amount: amount, date: date, paid: true, note: note);
}

class MonthPnl {
  final DateTime month;
  final String? propertyId;
  final int revenue, expenses, payouts;
  final Map<ExpenseCategory, int> byCategory;
  const MonthPnl({required this.month, this.propertyId, required this.revenue, required this.expenses, required this.payouts, this.byCategory = const {}});
  int get cost => expenses + payouts;
  int get profit => revenue - cost;
  double get margin => revenue == 0 ? 0 : profit / revenue;
}

bool _inMonth(DateTime d, DateTime m) => d.year == m.year && d.month == m.month;

/// [revenue] is recorded booking revenue per (propertyId, month); payouts count only when marked paid.
MonthPnl pnl({required DateTime month, String? propertyId, required int revenue, required List<Expense> expenses, required List<Payout> payouts}) {
  bool prop(String p) => propertyId == null || p == propertyId;
  final ex = expenses.where((e) => prop(e.propertyId) && _inMonth(e.date, month));
  final byCat = <ExpenseCategory, int>{};
  for (final e in ex) {
    byCat[e.category] = (byCat[e.category] ?? 0) + e.amount;
  }
  return MonthPnl(month: month, propertyId: propertyId, revenue: revenue, byCategory: byCat,
      expenses: ex.fold(0, (s, e) => s + e.amount),
      payouts: payouts.where((p) => p.paid && prop(p.propertyId) && _inMonth(p.date, month)).fold(0, (s, p) => s + p.amount));
}

String expensesCsv(List<Expense> xs) => [
      'Date,Property,Category,Amount,Mode,Note,Receipt',
      for (final e in xs)
        '${e.date.toIso8601String().substring(0, 10)},${e.propertyId},${e.category.name},${e.amount},${e.mode},"${e.note.replaceAll('"', '""')}",${e.receiptPhotoUrl ?? ''}',
    ].join('\n');
