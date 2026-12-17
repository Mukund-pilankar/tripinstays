import 'dart:convert';
import 'package:http/http.dart' as http;
import '../../features/leads/domain/lead.dart';
import '../../features/plans/domain/add_on.dart';
import '../../features/templates/domain/template.dart';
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
        _ => code.length > 12 ? code : 'Request failed ($code)',
      };
}

/// Thin JSON client. The data layer talks only to this, so pointing at the tripinstays.com API later
/// means changing [apiBase] and the paths/mappers below.
class Http {
  static String? token = const String.fromEnvironment('API_TOKEN') == '' ? null : const String.fromEnvironment('API_TOKEN');
  static Future<dynamic> call(String method, String path, [Object? body]) async {
    final r = http.Request(method, Uri.parse('$apiBase/api/v1$path'))
      ..headers.addAll({'Content-Type': 'application/json', if (token != null) 'Authorization': 'Bearer $token'})
      ..body = body == null ? '' : jsonEncode(body);
    final res = await http.Response.fromStream(await r.send().timeout(const Duration(seconds: 20)));
    final data = res.body.isEmpty ? null : (res.headers['content-type']?.contains('json') ?? false) ? jsonDecode(res.body) : res.body;
    if (res.statusCode >= 400) throw ApiException(res.statusCode, data is Map ? '${data['error']}' : '${res.statusCode}');
    return data;
  }

  /// Multipart upload of files under one field name (for property photos).
  static Future<dynamic> upload(String path, String field, List<(String, List<int>)> files) async {
    final r = http.MultipartRequest('POST', Uri.parse('$apiBase/api/v1$path'))..headers.addAll({if (token != null) 'Authorization': 'Bearer $token'});
    for (final (name, bytes) in files) {
      r.files.add(http.MultipartFile.fromBytes(field, bytes, filename: name));
    }
    final res = await http.Response.fromStream(await r.send().timeout(const Duration(seconds: 120)));
    final data = res.body.isEmpty ? null : jsonDecode(res.body);
    if (res.statusCode >= 400) throw ApiException(res.statusCode, data is Map ? '${data['error']}' : '${res.statusCode}');
    return data;
  }
}

DateTime _dt(Object? v) => DateTime.tryParse('$v')?.toLocal() ?? DateTime.now();
int num0(Object? v) => v is num ? v.toInt() : (num.tryParse('${v ?? ''}') ?? 0).toInt();

const _toLead = {'new': LeadStatus.fresh, 'contacted': LeadStatus.contacted, 'closed': LeadStatus.confirmed};
const _fromLead = {LeadStatus.fresh: 'new', LeadStatus.contacted: 'contacted', LeadStatus.followUp: 'follow_up', LeadStatus.confirmed: 'booked', LeadStatus.lost: 'lost'};

/// Live tripinstays.com owner API (PHP + MySQL). Features it doesn't serve yet fall back to sample data.
class HttpApi extends MockApi {
  @override
  Future<List<Lead>> leads() async => [
        for (final l in await Http.call('GET', '/leads') as List)
          Lead(id: '${l['id']}', name: l['name'] ?? '', phone: l['phone'] ?? '', propertyId: '${l['property_id'] ?? ''}',
              source: LeadSource.values.where((e) => e.name == l['source']).firstOrNull ?? LeadSource.other,
              status: _toLead[l['status']] ?? LeadStatus.fresh, createdAt: _dt(l['created_at'])),
      ];

  @override
  Future<Lead> updateLeadStatus(String id, LeadStatus status) async {
    await Http.call('PATCH', '/leads/$id', {'status': _fromLead[status]});
    return (await leads()).firstWhere((l) => l.id == id);
  }

  @override
  Future<List<WaTemplate>> templates() async => [
        for (final t in await Http.call('GET', '/wa/templates') as List)
          WaTemplate(id: '${t['id']}', name: '${t['name']}', numberId: '${t['numberId']}', language: '${t['language']}', body: '${t['body']}',
              status: TemplateStatus.values.where((s) => s.name == t['status']).firstOrNull ?? TemplateStatus.pending,
              category: TemplateCategory.values.where((c) => c.name == t['category']).firstOrNull ?? TemplateCategory.utility),
      ];

  @override
  Future<WaTemplate> submitTemplate(WaTemplate t) async {
    final r = await Http.call('POST', '/wa/templates', {'name': t.name, 'body': t.body, 'language': t.language, 'category': t.category.name});
    return WaTemplate(id: '${r['id']}', name: t.name, numberId: t.numberId, language: t.language, body: t.body, category: t.category, status: TemplateStatus.pending);
  }

  @override
  Future<List<AddOn>> addOns() async {
    final sample = {for (final a in await super.addOns()) a.id: a};
    final r = await Http.call('GET', '/plans');
    return [
      for (final a in r['addons'] as List)
        AddOn(id: a['id'], name: a['name'], monthlyPriceInr: num0(a['monthlyPriceInr']), features: sample[a['id']]?.features ?? const [],
            monthlyCredits: sample[a['id']]?.monthlyCredits ?? 0, activeUntil: a['activeUntil'] == null ? null : DateTime.tryParse('${a['activeUntil']}')),
    ];
  }

  @override
  Future<String> purchaseLink({String? addOnId, String? creditPackId}) async {
    if (addOnId == null) throw ApiException(400, 'Message credit packs are coming soon');
    return '${(await Http.call('POST', '/purchases', {'addOnId': addOnId}))['paymentLink']}';
  }

  @override
  Future<List<WaNumber>> waNumbers() async => [
        for (final n in await Http.call('GET', '/wa/numbers') as List)
          WaNumber(id: '${n['id']}', displayPhone: n['display_phone'] ?? '', label: n['verified_name'] ?? 'WhatsApp', wabaId: '${n['waba_id']}'),
      ];

  @override
  Future<List<Conversation>> conversations() async => [
        for (final c in await Http.call('GET', '/wa/conversations') as List)
          Conversation(id: '${c['guest_phone']}', numberId: '${c['number_id'] ?? ''}', guestName: c['guest_name'] ?? '${c['guest_phone']}', guestPhone: '${c['guest_phone']}', messages: [
            for (final m in await Http.call('GET', '/wa/conversations/${c['guest_phone']}') as List)
              WaMessage(id: '${m['id']}', text: m['text'] ?? '', outgoing: num0(m['outgoing']) == 1, at: _dt(m['created_at']), status: m['status'] ?? 'sent'),
          ]),
      ];

  @override
  Future<Conversation> sendText(String id, String text) async {
    await Http.call('POST', '/wa/send', {'guestPhone': id, 'text': text});
    return (await conversations()).firstWhere((c) => c.id == id);
  }
}

/// Owner login against the backend (phone OTP).
class AuthApi {
  static Future<void> password(String email, String pass) async =>
      Http.token = (await Http.call('POST', '/auth/password', {'email': email, 'password': pass}))['token'];
  static Future<void> requestOtp(String phone) => Http.call('POST', '/auth/otp', {'phone': phone});
  static Future<void> verify(String phone, String code) async {
    final r = await Http.call('POST', '/auth/verify', {'phone': phone, 'code': code});
    Http.token = r['token'];
  }
}

/// TripInStays Premium status (the site's own yearly subscription) for the Plans screen.
class PlanStatus {
  final bool premium;
  final DateTime? expires;
  final String manageUrl;
  const PlanStatus(this.premium, this.expires, this.manageUrl);
  static Future<PlanStatus> load() async {
    final r = (await Http.call('GET', '/plans'))['premium'];
    final url = '${r['manageUrl']}';
    return PlanStatus(r['active'] == true, DateTime.tryParse('${r['expires']}'), url.startsWith('http') ? url : 'https://tripinstays.com/owner/subscription');
  }
}
