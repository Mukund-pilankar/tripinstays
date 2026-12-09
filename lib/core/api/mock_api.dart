import '../../features/leads/domain/lead.dart';
import '../../features/whatsapp/domain/whatsapp.dart';
import '../../features/automations/domain/automation.dart';
import '../../features/credits/domain/credits.dart';
import '../../features/guests/domain/guest.dart';
import '../../features/plans/domain/add_on.dart';
import '../../features/templates/domain/template.dart';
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

  // ---------- Phase 2 foundation ----------
  final _addOns = const [
    AddOn(id: AddOnIds.engage, name: 'Engage', monthlyPriceInr: 1499, features: ['Instant auto-reply', 'Automatic follow-ups', 'Missed-lead escalation', 'Response score', 'Review requests']),
    AddOn(id: AddOnIds.grow, name: 'Grow', monthlyPriceInr: 3999, monthlyCredits: 1000, features: ['Everything in Engage', 'Past-guest CRM', 'Birthday and anniversary messages', 'Festival campaigns', 'Referrals', 'Monthly message credits']),
    AddOn(id: AddOnIds.managed, name: 'Managed', monthlyPriceInr: 7999, monthlyCredits: 2500, features: ['Everything in Grow', 'TripInStays team tele-calls your leads', 'Managed marketing campaigns']),
  ];
  late final Map<String, Guest> _guests = {
    'g1': Guest(id: 'g1', name: 'Amit Shah', phone: '+919820000003', city: 'Pune', lifetimeStays: 2, lifetimeValueInr: 36000, marketingOptIn: true, optInAt: _now.subtract(const Duration(days: 40)), optInSource: 'checkin_form', source: GuestSource.portal, tags: const ['family']),
    'g2': Guest(id: 'g2', name: 'Amit S', phone: '+919820000003', lifetimeStays: 1, lifetimeValueInr: 12000, source: GuestSource.walkIn),
  };
  late final List<WaTemplate> _templates = [
    for (final (i, t) in starterTemplates.indexed) ...[
      WaTemplate(id: 't${i}en', name: t.$1, numberId: 'n1', language: 'en', body: t.$3, category: t.$2, status: TemplateStatus.approved),
      WaTemplate(id: 't${i}hi', name: t.$1, numberId: 'n1', language: 'hi', body: t.$4, category: t.$2, status: i.isEven ? TemplateStatus.approved : TemplateStatus.pending),
    ],
  ];
  late final _wallet = CreditWallet(120, [CreditTxn(_now.subtract(const Duration(days: 5)), 200, 'Pack purchase'), CreditTxn(_now.subtract(const Duration(days: 2)), -80, 'Diwali campaign')]);
  late final List<AutomationRule> _rules = [
    const AutomationRule(id: 'a1', name: 'Instant auto-reply', trigger: Trigger.leadCreated, action: ActionType.sendTemplate, templateName: 'lead_auto_reply'),
    const AutomationRule(id: 'a2', name: 'Follow-up after 4h', trigger: Trigger.leadNoReply, delay: Duration(hours: 4), action: ActionType.sendTemplate, templateName: 'follow_up_1'),
    const AutomationRule(id: 'a3', name: 'Escalate missed lead', trigger: Trigger.leadNoReply, delay: Duration(minutes: 30), action: ActionType.escalate, enabled: false),
  ];

  @override
  Future<List<AddOn>> addOns() => _d(_addOns);
  @override
  Future<String> purchaseLink({String? addOnId, String? creditPackId}) => _d('https://rzp.io/l/mock-${addOnId ?? creditPackId}');
  @override
  Future<List<Guest>> guests() => _d(_guests.values.toList());
  @override
  Future<Guest> upsertGuestFromLead(Lead lead) {
    final phone = normalizePhone(lead.phone);
    final existing = _guests.values.where((g) => g.phone == phone).firstOrNull;
    if (existing != null) return _d(existing);
    final g = Guest(id: 'g${_guests.length + 1}', name: lead.name, phone: phone, familySize: lead.guests,
        source: GuestSource.values.byName(lead.source.name));
    _guests[g.id] = g;
    return _d(g);
  }
  @override
  Future<Guest> mergeGuests(String keepId, String duplicateId) =>
      _d(_guests[keepId] = mergeGuestRecords(_guests[keepId]!, _guests.remove(duplicateId)!));
  @override
  Future<Guest> setOptIn(String id, bool optIn, String source) =>
      _d(_guests[id] = _guests[id]!.copyWith(marketingOptIn: optIn, optInAt: DateTime.now(), optInSource: source));
  @override
  Future<List<WaTemplate>> templates() => _d(List.of(_templates));
  @override
  Future<WaTemplate> submitTemplate(WaTemplate t) {
    final s = WaTemplate(id: 't${_templates.length}', name: t.name, numberId: t.numberId, language: t.language, body: t.body, category: t.category, status: TemplateStatus.pending);
    _templates.add(s);
    return _d(s);
  }
  @override
  Future<CreditWallet> wallet() => _d(_wallet);
  @override
  Future<List<CreditPack>> creditPacks() => _d(const [CreditPack('c500', 500, 499), CreditPack('c2000', 2000, 1799), CreditPack('c5000', 5000, 3999)]);
  @override
  Future<CreditPricing> creditPricing() => _d(const CreditPricing());
  @override
  Future<List<AutomationRule>> automations() => _d(List.of(_rules));
  @override
  Future<AutomationRule> saveAutomation(AutomationRule r) {
    final i = _rules.indexWhere((x) => x.id == r.id);
    i < 0 ? _rules.add(r) : _rules[i] = r;
    return _d(r);
  }
  @override
  Future<List<AutomationRun>> automationRuns() => _d([
        AutomationRun('a1', 'Rahul Mehta', _now.subtract(const Duration(minutes: 19)), RunStatus.read),
        AutomationRun('a2', 'Priya Nair', _now.subtract(const Duration(hours: 1)), RunStatus.delivered),
        AutomationRun('a2', 'Karan Joshi', _now.subtract(const Duration(hours: 3)), RunStatus.failed, 'Template pending approval'),
      ]);
}
