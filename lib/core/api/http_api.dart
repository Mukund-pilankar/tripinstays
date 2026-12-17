import 'dart:convert';
import 'package:http/http.dart' as http;
import '../../features/guests/domain/guest.dart';
import '../../features/leads/domain/lead.dart';
import '../../features/plans/domain/add_on.dart';
import '../../features/credits/domain/credits.dart';
import '../../features/whatsapp/domain/whatsapp.dart';
import 'mock_api.dart';

/// Backend base URL, set at build time: --dart-define=API_BASE=https://api.example.com
const apiBase = String.fromEnvironment('API_BASE');
bool get useRealApi => apiBase.isNotEmpty;

class ApiException implements Exception {
  final int status;
  final String code;
  ApiException(this.status, this.code);
  @override
  String toString() => switch (code) {
        'otp_wrong' => 'Wrong OTP',
        'otp_expired' => 'OTP expired, request a new one',
        'window_closed' => '24-hour window closed: send an approved template',
        'overlap' => 'These dates overlap another booking',
        'plan_limit' => 'Free plan limit reached',
        _ => 'Request failed ($code)',
      };
}

/// Thin JSON client. The data layer talks only to this, so pointing at the tripinstays.com API later
/// means changing [apiBase] and the paths/mappers below.
class Http {
  static String? token;
  static Future<dynamic> call(String method, String path, [Object? body]) async {
    final r = http.Request(method, Uri.parse('$apiBase/api/v1$path'))
      ..headers.addAll({'Content-Type': 'application/json', if (token != null) 'Authorization': 'Bearer $token'})
      ..body = body == null ? '' : jsonEncode(body);
    final res = await http.Response.fromStream(await r.send().timeout(const Duration(seconds: 20)));
    final data = res.body.isEmpty ? null : (res.headers['content-type']?.contains('json') ?? false) ? jsonDecode(res.body) : res.body;
    if (res.statusCode >= 400) throw ApiException(res.statusCode, data is Map ? '${data['error']}' : '${res.statusCode}');
    return data;
  }
}

DateTime _dt(Object? v) => DateTime.tryParse('$v')?.toLocal() ?? DateTime.now();
T _enum<T extends Enum>(List<T> values, Object? name, T fallback) => values.where((e) => e.name == name).firstOrNull ?? fallback;

/// Real backend for the core data. Features the backend doesn't serve yet fall back to sample data.
class HttpApi extends MockApi {
  @override
  Future<List<Lead>> leads() async => [
        for (final l in await Http.call('GET', '/leads') as List)
          Lead(id: l['id'], name: l['name'] ?? '', phone: l['phone'] ?? '', propertyId: l['property_id'] ?? '',
              source: _enum(LeadSource.values, l['source'] == 'walk_in' ? 'walkIn' : l['source'], LeadSource.other),
              status: _enum(LeadStatus.values, l['status'], LeadStatus.fresh), createdAt: _dt(l['created_at'])),
      ];

  @override
  Future<Lead> updateLeadStatus(String id, LeadStatus status) async {
    await Http.call('PATCH', '/leads/$id', {'status': status.name});
    return (await leads()).firstWhere((l) => l.id == id);
  }

  @override
  Future<List<WaNumber>> waNumbers() async => [
        for (final n in await Http.call('GET', '/wa/numbers') as List)
          WaNumber(id: n['id'], displayPhone: n['display'] ?? '', label: n['display'] ?? 'Number', wabaId: n['waba_id'] ?? ''),
      ];

  @override
  Future<List<Conversation>> conversations() async => [
        for (final c in await Http.call('GET', '/wa/conversations') as List)
          Conversation(id: c['id'], numberId: c['numberId'] ?? '', guestName: c['guestName'] ?? '', guestPhone: c['guestPhone'] ?? '', messages: [
            for (final m in c['messages'] as List) WaMessage(id: m['id'], text: m['text'] ?? '', outgoing: m['outgoing'] == true, at: _dt(m['at']), status: m['status'] ?? 'sent'),
          ]),
      ];

  @override
  Future<Conversation> sendText(String id, String text) async {
    await Http.call('POST', '/wa/send', {'guestPhone': id, 'text': text});
    return (await conversations()).firstWhere((c) => c.id == id);
  }

  @override
  Future<List<AddOn>> addOns() async {
    final names = {AddOnIds.engage: 'Engage', AddOnIds.grow: 'Grow', AddOnIds.managed: 'Managed'};
    final sample = {for (final a in await super.addOns()) a.id: a};
    return [
      for (final a in await Http.call('GET', '/addons') as List)
        AddOn(id: a['id'], name: names[a['id']] ?? a['id'], monthlyPriceInr: a['monthlyPriceInr'], features: sample[a['id']]?.features ?? const [], monthlyCredits: sample[a['id']]?.monthlyCredits ?? 0),
    ];
  }

  @override
  Future<String> purchaseLink({String? addOnId, String? creditPackId}) async =>
      (await Http.call('POST', '/purchases', {if (addOnId != null) 'addOnId': addOnId, if (creditPackId != null) 'creditPackId': creditPackId}))['paymentLink'];

  @override
  Future<List<Guest>> guests() async => [
        for (final g in await Http.call('GET', '/guests') as List)
          () {
            final d = g['data_json'] is String ? jsonDecode(g['data_json']) as Map : const {};
            return Guest(id: g['id'], name: g['name'] ?? '', phone: g['phone'] ?? '', marketingOptIn: g['opt_in'] == 1, optInSource: g['opt_in_source'],
                lifetimeStays: (d['lifetimeStays'] ?? 0) as int, tags: [for (final t in (d['tags'] ?? const []) as List) '$t']);
          }(),
      ];

  @override
  Future<Guest> upsertGuestFromLead(Lead lead) async {
    final g = await Http.call('POST', '/guests/from-lead/${lead.id}');
    return Guest(id: g['id'], name: g['name'], phone: g['phone']);
  }

  @override
  Future<Guest> setOptIn(String id, bool optIn, String source) async {
    await Http.call('POST', '/guests/$id/opt-in', {'optIn': optIn, 'source': source});
    return (await guests()).firstWhere((g) => g.id == id);
  }

  @override
  Future<CreditWallet> wallet() async => CreditWallet((await Http.call('GET', '/credits/wallet'))['balance'] as int, const []);

  @override
  Future<List<CreditPack>> creditPacks() async =>
      [for (final p in await Http.call('GET', '/credits/packs') as List) CreditPack(p['id'], p['credits'], p['priceInr'])];
}

/// Owner login against the backend (phone OTP).
class AuthApi {
  static Future<void> requestOtp(String phone) => Http.call('POST', '/auth/otp', {'phone': phone});
  static Future<void> verify(String phone, String code) async {
    final r = await Http.call('POST', '/auth/verify', {'phone': phone, 'code': code});
    Http.token = r['token'];
  }
}
