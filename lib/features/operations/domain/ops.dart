enum TaskKind { housekeeping, maintenance, staff }
enum TaskStatus { open, inProgress, done }
enum Priority { low, normal, urgent }

class CheckItem {
  final String label;
  final bool done;
  const CheckItem(this.label, [this.done = false]);
}

class OpsTask {
  final String id, title, propertyId;
  final TaskKind kind;
  final TaskStatus status;
  final Priority priority;
  final String? assignee, bookingId, photoUrl;
  final DateTime due;
  final List<CheckItem> checklist;
  final int? costInr; // maintenance cost, recorded as an expense when done
  const OpsTask({required this.id, required this.title, required this.propertyId, required this.kind, required this.due,
      this.status = TaskStatus.open, this.priority = Priority.normal, this.assignee, this.bookingId, this.photoUrl, this.checklist = const [], this.costInr});

  double get progress => checklist.isEmpty ? (status == TaskStatus.done ? 1 : 0) : checklist.where((c) => c.done).length / checklist.length;
  bool isOverdue(DateTime now) => status != TaskStatus.done && now.isAfter(due);

  OpsTask copyWith({TaskStatus? status, List<CheckItem>? checklist, String? assignee}) => OpsTask(id: id, title: title, propertyId: propertyId, kind: kind,
      due: due, status: status ?? this.status, priority: priority, assignee: assignee ?? this.assignee, bookingId: bookingId, photoUrl: photoUrl,
      checklist: checklist ?? this.checklist, costInr: costInr);

  /// Ticking an item; the task is done when every item is ticked.
  OpsTask toggle(int i) {
    final list = [for (var j = 0; j < checklist.length; j++) j == i ? CheckItem(checklist[j].label, !checklist[j].done) : checklist[j]];
    final all = list.every((c) => c.done);
    return copyWith(checklist: list, status: all ? TaskStatus.done : (list.any((c) => c.done) ? TaskStatus.inProgress : TaskStatus.open));
  }
}

const turnoverChecklist = ['Change bed linen', 'Clean bathrooms', 'Restock toiletries', 'Sweep and mop', 'Check AC, geyser, TV remote', 'Clean pool', 'Empty bins', 'Photo of ready rooms'];

/// A check-out creates a turnover housekeeping task due before the next check-in (or 4 hours later).
OpsTask turnoverTask({required String bookingId, required String propertyId, required DateTime checkout, DateTime? nextCheckIn}) => OpsTask(
    id: 'hk_$bookingId', title: 'Turnover cleaning', propertyId: propertyId, kind: TaskKind.housekeeping, bookingId: bookingId,
    due: nextCheckIn ?? checkout.add(const Duration(hours: 4)), priority: nextCheckIn != null && nextCheckIn.difference(checkout).inHours < 6 ? Priority.urgent : Priority.normal,
    checklist: [for (final c in turnoverChecklist) CheckItem(c)]);
