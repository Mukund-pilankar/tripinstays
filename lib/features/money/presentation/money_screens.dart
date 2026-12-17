import 'package:tripinstays_owner/app/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/widgets/async_list.dart';
import '../data/money_api.dart';
import '../domain/money.dart';

const _props = {null: 'All properties', 'p1': 'Lonavala Villa', 'p2': 'Alibaug Cottage'};
final _inr = NumberFormat.decimalPattern('en_IN');

/// Profit per property per month with category breakdown and CSV export.
class MoneyScreen extends ConsumerStatefulWidget {
  const MoneyScreen({super.key});
  @override
  ConsumerState<MoneyScreen> createState() => _M();
}

class _M extends ConsumerState<MoneyScreen> {
  DateTime month = DateTime(DateTime.now().year, DateTime.now().month);
  String? prop;
  @override
  Widget build(BuildContext context) {
    final ex = ref.watch(expensesProvider).valueOrNull ?? [];
    final po = ref.watch(payoutsProvider).valueOrNull ?? [];
    final rev = ref.watch(revenueProvider((month, prop))).valueOrNull ?? 0;
    final p = pnl(month: month, propertyId: prop, revenue: rev, expenses: ex, payouts: po);
    return Scaffold(
      appBar: AppBar(title: const Text('Money'), actions: [
        IconButton(
          icon: const Icon(Icons.download),
          tooltip: 'Export expenses CSV',
          onPressed: () {
            Clipboard.setData(ClipboardData(text: expensesCsv(ex)));
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Expenses CSV copied')));
          },
        ),
      ]),
      floatingActionButton: FloatingActionButton.extended(icon: const Icon(Icons.add), label: const Text('Expense'), onPressed: () => _addExpense(context)),
      body: ListView(padding: const EdgeInsets.all(12), children: [
        Row(children: [
          IconButton(icon: const Icon(Icons.chevron_left), onPressed: () => setState(() => month = DateTime(month.year, month.month - 1))),
          Text(DateFormat.yMMMM().format(month)),
          IconButton(icon: const Icon(Icons.chevron_right), onPressed: () => setState(() => month = DateTime(month.year, month.month + 1))),
          const Spacer(),
          DropdownButton<String?>(value: prop, items: [for (final e in _props.entries) DropdownMenuItem(value: e.key, child: Text(e.value))], onChanged: (v) => setState(() => prop = v)),
        ]),
        Card(
          child: ListTile(
            title: Text('Profit ₹${_inr.format(p.profit)}', style: Theme.of(context).textTheme.titleLarge),
            subtitle: Text('Revenue ₹${_inr.format(p.revenue)} · expenses ₹${_inr.format(p.expenses)} · payouts ₹${_inr.format(p.payouts)} · margin ${(p.margin * 100).round()}%'),
          ),
        ),
        const Text('Recorded by you. TripInStays never handles your money.', style: TextStyle(fontStyle: FontStyle.italic)),
        for (final c in p.byCategory.entries) ListTile(title: Text(humanize(c.key.name)), trailing: Text('₹${_inr.format(c.value)}')),
        const Divider(),
        Text('Expenses', style: Theme.of(context).textTheme.titleMedium),
        for (final e in ex.where((e) => (prop == null || e.propertyId == prop) && e.date.month == month.month && e.date.year == month.year))
          ListTile(
            leading: Icon(e.receiptPhotoUrl == null ? Icons.receipt_outlined : Icons.receipt),
            title: Text('${humanize(e.category.name)} · ₹${_inr.format(e.amount)}'),
            subtitle: Text('${DateFormat('d MMM').format(e.date)} · ${_props[e.propertyId] ?? 'All properties'} · ${e.mode} ${e.note}'),
          ),
      ]),
    );
  }

  Future<void> _addExpense(BuildContext context) async {
    final amt = TextEditingController(), note = TextEditingController();
    var cat = ExpenseCategory.groceries;
    var p = prop ?? 'p1';
    var receipt = false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: const Text('Record expense'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: amt, decoration: const InputDecoration(labelText: 'Amount ₹'), keyboardType: TextInputType.number, inputFormatters: [FilteringTextInputFormatter.digitsOnly]),
            DropdownButtonFormField(value: cat, items: [for (final x in ExpenseCategory.values) DropdownMenuItem(value: x, child: Text(humanize(x.name)))], onChanged: (v) => cat = v!),
            DropdownButtonFormField(value: p, items: const [DropdownMenuItem(value: 'p1', child: Text('Lonavala Villa')), DropdownMenuItem(value: 'p2', child: Text('Alibaug Cottage'))], onChanged: (v) => p = v!),
            TextField(controller: note, decoration: const InputDecoration(labelText: 'Note')),
            CheckboxListTile(value: receipt, title: const Text('Attach receipt photo'), secondary: const Icon(Icons.camera_alt), onChanged: (v) => set(() => receipt = v!)),
          ]),
          actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Save'))],
        ),
      ),
    );
    if (ok != true || (int.tryParse(amt.text) ?? 0) <= 0) return;
    await ref.read(moneyApiProvider).addExpense(Expense(id: 'e${DateTime.now().millisecondsSinceEpoch}', propertyId: p, category: cat,
        amount: int.parse(amt.text), date: DateTime.now(), note: note.text, receiptPhotoUrl: receipt ? 'pending_upload.jpg' : null));
    ref.invalidate(expensesProvider);
  }
}

/// Staff and caretaker payouts the owner pays directly.
class PayoutsScreen extends StatelessWidget {
  const PayoutsScreen({super.key});
  @override
  Widget build(BuildContext context) => AsyncScreen<List<Payout>>(
        title: 'Staff payouts',
        provider: payoutsProvider,
        builder: (context, ref, ps) => ListView(children: [
          for (final p in ps)
            ListTile(
              title: Text('${p.payee} (${humanize(p.role.name)}) · ₹${_inr.format(p.amount)}'),
              subtitle: Text('${_props[p.propertyId] ?? 'Property'} · ${DateFormat('d MMM').format(p.date)}'),
              trailing: p.paid
                  ? const Chip(label: Text('Paid'))
                  : TextButton(
                      child: const Text('Mark paid'),
                      onPressed: () async {
                        await ref.read(moneyApiProvider).savePayout(p.markPaid());
                        ref.invalidate(payoutsProvider);
                      }),
            ),
          const ListTile(title: Text('You pay staff directly; this is your record.')),
        ]),
      );
}
