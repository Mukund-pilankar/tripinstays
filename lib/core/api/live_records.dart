import '../../features/engagement/data/engagement_api.dart';
import '../../features/engagement/domain/engagement.dart';
import '../../features/experience/domain/experience.dart';
import '../../features/food/data/food_api.dart';
import '../../features/food/domain/food.dart';
import '../../features/operations/data/ops_api.dart';
import '../../features/operations/domain/ops.dart';
import 'http_api.dart';

/// Owner records kept on the live server (menu, stock, operations tasks, campaigns).
T _e<T extends Enum>(List<T> v, Object? n, T d) => v.where((x) => x.name == n).firstOrNull ?? d;
Future<List<Map<String, dynamic>>> _list(String kind) async => [for (final r in await Http.call('GET', '/records/$kind') as List) Map<String, dynamic>.from(r)];
Future<void> _put(String kind, String id, Map<String, Object?> data) => Http.call('PUT', '/records/$kind/$id', data);

class HttpFoodApi implements FoodApi {
  @override
  Future<List<MenuItem>> menu() async => [
        for (final m in await _list('menu'))
          MenuItem(id: '${m['id']}', name: '${m['name']}', propertyId: '${m['propertyId'] ?? ''}', slot: _e(MealSlot.values, m['slot'], MealSlot.allDay),
              type: _e(MealType.values, m['type'], MealType.veg), priceInr: num0(m['priceInr']), available: m['available'] != false),
      ];
  @override
  Future<MenuItem> saveMenuItem(MenuItem m) async {
    await _put('menu', m.id, {'name': m.name, 'propertyId': m.propertyId, 'slot': m.slot.name, 'type': m.type.name, 'priceInr': m.priceInr, 'available': m.available});
    return m;
  }
  @override
  Future<List<StockItem>> stock() async => [
        for (final s in await _list('stock')) StockItem(id: '${s['id']}', name: '${s['name']}', propertyId: '${s['propertyId'] ?? ''}', qty: num0(s['qty']), lowAt: num0(s['lowAt'] ?? 2)),
      ];
  @override
  Future<StockItem> saveStock(StockItem s) async {
    await _put('stock', s.id, {'name': s.name, 'propertyId': s.propertyId, 'qty': s.qty, 'lowAt': s.lowAt});
    return s;
  }
}

class HttpOpsApi implements OpsApi {
  @override
  Future<List<OpsTask>> tasks() async => [
        for (final t in await _list('ops_tasks'))
          OpsTask(id: '${t['id']}', title: '${t['title'] ?? ''}', propertyId: '${t['propertyId'] ?? ''}', kind: _e(TaskKind.values, t['kind'], TaskKind.housekeeping),
              due: DateTime.tryParse('${t['due']}')?.toLocal() ?? DateTime.now(), status: _e(TaskStatus.values, t['status'], TaskStatus.open),
              priority: _e(Priority.values, t['priority'], Priority.normal), assignee: t['assignee'], bookingId: t['bookingId'],
              costInr: t['costInr'] == null ? null : num0(t['costInr']),
              checklist: [for (final c in (t['checklist'] ?? const []) as List) CheckItem('${c['label']}', c['done'] == true)]),
      ];
  @override
  Future<OpsTask> save(OpsTask t) async {
    await _put('ops_tasks', t.id, {
      'title': t.title, 'propertyId': t.propertyId, 'kind': t.kind.name, 'due': t.due.toUtc().toIso8601String(), 'status': t.status.name, 'priority': t.priority.name,
      'assignee': t.assignee, 'bookingId': t.bookingId, 'costInr': t.costInr, 'checklist': [for (final c in t.checklist) {'label': c.label, 'done': c.done}],
    });
    return t;
  }
}

/// Campaigns are stored on the server and sent through the owner's connected WhatsApp number.
class HttpEngagementApi extends MockEngagementApi {
  Map<String, Object?> _json(Campaign c, CampaignStatus s) => {
        'name': c.name, 'segmentId': c.segmentId, 'templateName': c.templateName, 'creative': c.creative, 'scheduledAt': c.scheduledAt.toUtc().toIso8601String(),
        'status': s.name, 'sent': c.sent, 'variableCount': 1,
      };
  @override
  Future<List<Campaign>> campaigns() async => [
        for (final c in await _list('campaigns'))
          Campaign(id: '${c['id']}', name: '${c['name']}', segmentId: '${c['segmentId'] ?? ''}', templateName: '${c['templateName'] ?? ''}', creative: c['creative'],
              scheduledAt: DateTime.tryParse('${c['scheduledAt']}')?.toLocal() ?? DateTime.now(), status: _e(CampaignStatus.values, c['status'], CampaignStatus.draft), sent: num0(c['sent'])),
      ];
  @override
  Future<Campaign> scheduleCampaign(Campaign c) async {
    await _put('campaigns', c.id, _json(c, CampaignStatus.awaitingApproval));
    return c;
  }
  @override
  Future<Campaign> approveCampaign(String id) async {
    final c = (await campaigns()).firstWhere((x) => x.id == id);
    await _put('campaigns', id, _json(c, CampaignStatus.scheduled));
    await Http.call('POST', '/campaigns/$id/send');
    return (await campaigns()).firstWhere((x) => x.id == id);
  }
}
