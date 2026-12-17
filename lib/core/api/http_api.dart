import 'dart:convert';
import 'package:http/http.dart' as http;
import '../../features/leads/domain/lead.dart';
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
