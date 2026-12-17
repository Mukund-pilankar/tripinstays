import '../../../core/api/http_api.dart';
import '../../../core/api/live_records.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../domain/ops.dart';

abstract class OpsApi {
  Future<List<OpsTask>> tasks();
  Future<OpsTask> save(OpsTask t);
}

class MockOpsApi implements OpsApi {
  static final _n = DateTime.now();
  final _t = <OpsTask>[
    turnoverTask(bookingId: 'b2', propertyId: 'p1', checkout: _n, nextCheckIn: _n.add(const Duration(hours: 3))),
    OpsTask(id: 'm1', title: 'Pool pump making noise', propertyId: 'p2', kind: TaskKind.maintenance, due: _n.add(const Duration(days: 1)), assignee: 'Santosh', costInr: 1800),
    OpsTask(id: 's1', title: 'Buy gas cylinder', propertyId: 'p1', kind: TaskKind.staff, due: _n.subtract(const Duration(hours: 2)), assignee: 'Lata'),
  ];
  @override
  Future<List<OpsTask>> tasks() async => List.of(_t);
  @override
  Future<OpsTask> save(OpsTask t) async {
    final i = _t.indexWhere((x) => x.id == t.id);
    i < 0 ? _t.add(t) : _t[i] = t;
    return t;
  }
}

final opsApiProvider = Provider<OpsApi>((_) => useRealApi ? HttpOpsApi() : MockOpsApi());
final tasksProvider = FutureProvider((ref) => ref.watch(opsApiProvider).tasks());
