import '../../features/experience/data/experience_api.dart';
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

/// Guest experience on live data: reviews come from the site's reviews table, the rest are owner records.
class HttpExperienceApi extends MockExperienceApi {
  static const _labels = {'pets': 'Pets allowed', 'unmarried_couples': 'Unmarried couples', 'groups': 'Groups / bachelors', 'alcohol': 'Alcohol',
    'loud_music': 'Loud music', 'outside_food': 'Outside food', 'smoking': 'Smoking', 'early_late_checkin': 'Early / late check-in',
    'cancellation': 'Free cancellation', 'id_required': 'ID for all adults'};
  Future<Map<String, dynamic>?> _one(String kind, String id) async => (await _list(kind)).where((r) => r['id'] == id).firstOrNull;
  List<NearbyPlace> _places(Object? v) => [for (final p in (v ?? const []) as List) NearbyPlace('${p['category']}', '${p['name']}', num0(p['km']).toDouble())];

  @override
  Future<List<Policy>> policies(String id) async {
    final saved = {for (final r in await _list('policies')) r['id']: r};
    return [for (final k in policyKeys) Policy(k, _labels[k] ?? k, saved[k]?['allowed'] == true, '${saved[k]?['note'] ?? ''}')];
  }
  @override
  Future<List<Policy>> savePolicy(String id, Policy p) async {
    await _put('policies', p.key, {'allowed': p.allowed, 'note': p.note});
    return policies(id);
  }
  @override
  Future<List<VideoTour>> videos(String id) async => [for (final v in await _list('videos')) VideoTour('${v['title']}', '${v['url']}', '${v['coverUrl'] ?? ''}', v['roomName'])];
  @override
  Future<VideoTour> addVideo(String id, VideoTour v) async {
    await _put('videos', 'v${DateTime.now().millisecondsSinceEpoch}', {'title': v.title, 'url': v.url, 'coverUrl': v.coverUrl, 'roomName': v.roomName});
    return v;
  }
  @override
  Future<List<CatalogItem>> catalog(String id) async => [
        for (final c in await _list('catalog'))
          CatalogItem(id: '${c['id']}', name: '${c['name']}', category: '${c['category'] ?? 'meal'}', priceInr: num0(c['priceInr']).toInt(),
              leadTimeHours: num0(c['leadTimeHours'] ?? 24).toInt(), available: c['available'] != false),
      ];
  @override
  Future<List<OrderRequest>> orders() async => [
        for (final o in await _list('orders'))
          OrderRequest(id: '${o['id']}', bookingId: '${o['bookingId'] ?? ''}', guestName: '${o['guestName'] ?? ''}', itemId: '${o['itemId'] ?? ''}',
              itemName: '${o['itemName'] ?? ''}', qty: num0(o['qty'] ?? 1).toInt(), priceInr: num0(o['priceInr']).toInt(), inStay: o['inStay'] == true,
              status: _e(RequestStatus.values, o['status'], RequestStatus.pending), orderStatus: _e(OrderStatus.values, o['orderStatus'], OrderStatus.newOrder)),
      ];
  @override
  Future<OrderRequest> updateOrder(OrderRequest o) async {
    await _put('orders', o.id, {'bookingId': o.bookingId, 'guestName': o.guestName, 'itemId': o.itemId, 'itemName': o.itemName, 'qty': o.qty,
      'priceInr': o.priceInr, 'inStay': o.inStay, 'status': o.status.name, 'orderStatus': o.orderStatus.name});
    return o;
  }
  @override
  Future<Guidebook> guidebook(String id) async {
    final g = await _one('guidebook', 'main') ?? {};
    return Guidebook(wifiName: '${g['wifiName'] ?? ''}', wifiPassword: '${g['wifiPassword'] ?? ''}', houseRules: '${g['houseRules'] ?? ''}',
        checkoutSteps: '${g['checkoutSteps'] ?? ''}', link: '${g['link'] ?? ''}', howTos: Map<String, String>.from(g['howTos'] ?? const {}),
        eatVisit: _places(g['eatVisit']), emergency: Map<String, String>.from(g['emergency'] ?? const {}));
  }
  @override
  Future<DepositRefund> depositRefund(String id) async {
    final d = await _one('deposits', id);
    if (d == null) return const DepositRefund(deposit: 0);
    return DepositRefund(deposit: num0(d['deposit']).toInt(), mode: '${d['mode'] ?? 'upi'}', refundedAt: DateTime.tryParse('${d['refundedAt']}'),
        deductions: [for (final x in (d['deductions'] ?? const []) as List) Deduction('${x['reason']}', num0(x['amount']).toInt())]);
  }
  @override
  Future<DepositRefund> saveDepositRefund(String id, DepositRefund r) async {
    await _put('deposits', id, {'deposit': r.deposit, 'mode': r.mode, 'refundedAt': r.refundedAt?.toUtc().toIso8601String(),
      'deductions': [for (final x in r.deductions) {'reason': x.reason, 'amount': x.amount}]});
    return r;
  }
  @override
  Future<List<Review>> reviews() async => [
        for (final r in await Http.call('GET', '/reviews') as List)
          Review(id: '${r['id']}', guestName: '${r['guest_name'] ?? 'Guest'}', stars: num0(r['stars']).toInt(), text: '${r['text'] ?? ''}', ownerReply: r['owner_reply']),
      ];
  @override
  Future<Review> replyReview(String id, String reply) async {
    await Http.call('POST', '/reviews/$id/reply', {'reply': reply});
    return (await reviews()).firstWhere((r) => r.id == id);
  }
  @override
  Future<TrustInputs> trustInputs() async {
    final rs = await reviews();
    final avg = rs.isEmpty ? 0.0 : rs.fold<int>(0, (s, r) => s + r.stars) / rs.length;
    final replied = rs.isEmpty ? 1.0 : rs.where((r) => r.ownerReply != null).length / rs.length;
    return TrustInputs(replyRate: replied, medianResponseMin: 60, rating: avg, reviewCount: rs.length, propertyVerified: false, ownerVerified: false, cancellationRate: 0);
  }
  @override
  Future<RepeatOffer> repeatOffer() async {
    final o = await _one('settings', 'repeat_offer');
    if (o == null) return RepeatOffer('', DateTime.now().add(const Duration(days: 90)), false);
    return RepeatOffer('${o['text']}', DateTime.tryParse('${o['validUntil']}') ?? DateTime.now(), o['enabled'] != false);
  }
  @override
  Future<RepeatOffer> saveRepeatOffer(RepeatOffer o) async {
    await _put('settings', 'repeat_offer', {'text': o.text, 'validUntil': o.validUntil.toIso8601String(), 'enabled': o.enabled});
    return o;
  }
}
