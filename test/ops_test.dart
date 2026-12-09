import 'package:flutter_test/flutter_test.dart';
import 'package:tripinstays_owner/features/operations/domain/ops.dart';

void main() {
  test('turnover task and checklist completion', () {
    final co = DateTime(2026, 12, 9, 11);
    final t = turnoverTask(bookingId: 'b', propertyId: 'p', checkout: co, nextCheckIn: co.add(const Duration(hours: 3)));
    expect(t.priority, Priority.urgent);
    var x = t;
    for (var i = 0; i < x.checklist.length; i++) {
      x = x.toggle(i);
    }
    expect(x.status, TaskStatus.done);
    expect(t.toggle(0).status, TaskStatus.inProgress);
    expect(t.isOverdue(co.add(const Duration(hours: 4))), isTrue);
    expect(turnoverTask(bookingId: 'b', propertyId: 'p', checkout: co).due, co.add(const Duration(hours: 4)));
  });
}
