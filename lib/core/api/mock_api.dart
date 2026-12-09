import '../../features/leads/domain/lead.dart';
import '../../features/whatsapp/domain/whatsapp.dart';
import 'api_service.dart';

/// In-memory mock backend with realistic data.
class MockApi implements ApiService {
  final _now = DateTime.now();
  late final List<Lead> _leads = [
    Lead(id: 'l1', name: 'Rahul Mehta', phone: '+919820000001', propertyId: 'p1', source: LeadSource.portal, status: LeadStatus.fresh, createdAt: _now.subtract(const Duration(minutes: 20)), guests: 4),
    Lead(id: 'l2', name: 'Priya Nair', phone: '+919820000002', propertyId: 'p1', source: LeadSource.whatsapp, status: LeadStatus.contacted, createdAt: _now.subtract(const Duration(hours: 5))),
    Lead(id: 'l3', name: 'Amit Shah', phone: '+919820000003', propertyId: 'p2', source: LeadSource.portal, status: LeadStatus.confirmed, createdAt: _now.subtract(const Duration(days: 2)), guests: 8),
  ];
  final List<WaNumber> _numbers = [
    WaNumber(id: 'n1', displayPhone: '+91 98200 11111', label: 'Lonavala Villa', wabaId: 'waba_1'),
    WaNumber(id: 'n2', displayPhone: '+91 98200 22222', label: 'Alibaug Cottage', wabaId: 'waba_1'),
  ];
  late final Map<String, Conversation> _convs = {
    'c1': Conversation(id: 'c1', numberId: 'n1', guestName: 'Rahul Mehta', guestPhone: '+919820000001', messages: [
      WaMessage(id: 'm1', text: 'Hi, is the villa available 20–22 Dec for 4 people?', outgoing: false, at: _now.subtract(const Duration(minutes: 20))),
    ]),
    'c2': Conversation(id: 'c2', numberId: 'n2', guestName: 'Sneha Kulkarni', guestPhone: '+919820000004', assignedTo: 'staff_1', messages: [
      WaMessage(id: 'm2', text: 'Thanks for the stay!', outgoing: false, at: _now.subtract(const Duration(days: 3))),
      WaMessage(id: 'm3', text: 'Glad you liked it!', outgoing: true, at: _now.subtract(const Duration(days: 3)), status: 'read'),
    ]),
  };

  Future<T> _d<T>(T v) => Future.delayed(const Duration(milliseconds: 150), () => v);

  @override
  Future<List<Lead>> leads() => _d(List.of(_leads));
  @override
  Future<Lead> updateLeadStatus(String id, LeadStatus status) {
    final i = _leads.indexWhere((l) => l.id == id);
    _leads[i] = _leads[i].copyWith(status: status);
    return _d(_leads[i]);
  }

  @override
  Future<List<WaNumber>> waNumbers() => _d(List.of(_numbers));
  @override
  Future<WaNumber> connectWaNumber(String code) {
    if (_numbers.length >= maxNumbersPerOwner) throw StateError('Maximum $maxNumbersPerOwner numbers');
    final n = WaNumber(id: 'n${_numbers.length + 1}', displayPhone: '+91 98200 ${_numbers.length + 3}0000', label: 'New number', wabaId: 'waba_1');
    _numbers.add(n);
    return _d(n);
  }

  @override
  Future<List<Conversation>> conversations() => _d(_convs.values.toList());
  @override
  Future<Conversation> sendText(String id, String text) {
    final c = _convs[id]!;
    if (!c.windowOpen(DateTime.now())) throw StateError('24-hour window closed: send an approved template');
    _convs[id] = c.withMessage(WaMessage(id: 'm${DateTime.now().microsecondsSinceEpoch}', text: text, outgoing: true, at: DateTime.now()));
    return _d(_convs[id]!);
  }
}
