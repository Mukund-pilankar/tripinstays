import '../../../core/api/http_api.dart';
import '../../../core/api/live_records.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../domain/engagement.dart';

/// Phase 2.1 endpoints (see docs/api-phase2.md, "Guest Engagement").
abstract class EngagementApi {
  Future<List<AutoReplyConfig>> autoReplies();
  Future<AutoReplyConfig> saveAutoReply(AutoReplyConfig c);
  Future<FollowUpSequence> followUpSequence();
  Future<List<FollowUpState>> followUpStates();
  Future<EscalationConfig> escalation();
  Future<ResponseScore> responseScore({int days = 30});
  Future<List<Segment>> segments();
  Future<List<Festival>> festivals();
  Future<List<Campaign>> campaigns();
  Future<Campaign> scheduleCampaign(Campaign c);
  Future<List<Referral>> referrals();
  Future<Referral> markRewardGiven(String code);
  Future<List<AgentCall>> agentCalls();
  Future<void> sendAgentInstruction(String text);
  Future<Campaign> approveCampaign(String id);
}

class MockEngagementApi implements EngagementApi {
  final _now = DateTime.now();
  Future<T> _d<T>(T v) => Future.delayed(const Duration(milliseconds: 120), () => v);

  late final _auto = [
    const AutoReplyConfig(propertyId: 'p1', propertyName: 'Lonavala Villa', mediaIds: ['m1', 'm2']),
    const AutoReplyConfig(propertyId: 'p2', propertyName: 'Alibaug Cottage', enabled: false),
  ];
  late final _campaigns = [
    Campaign(id: 'cp1', name: 'Diwali getaway', segmentId: 's1', templateName: 'festival_offer', creative: 'diwali',
        scheduledAt: _now.subtract(const Duration(days: 40)), status: CampaignStatus.sent, sent: 80, delivered: 77, read: 61, replied: 14, leads: 9, bookingsRecorded: 3),
    Campaign(id: 'cp2', name: 'New Year (by TripInStays team)', segmentId: 's1', templateName: 'festival_offer', creative: 'new_year',
        scheduledAt: _now.add(const Duration(days: 5)), status: CampaignStatus.awaitingApproval),
  ];
  late final _refs = [const Referral(guestId: 'g1', guestName: 'Amit Shah', code: 'AMIT10', leads: 2)];

  @override
  Future<List<AutoReplyConfig>> autoReplies() => _d(List.of(_auto));
  @override
  Future<AutoReplyConfig> saveAutoReply(AutoReplyConfig c) {
    _auto[_auto.indexWhere((x) => x.propertyId == c.propertyId)] = c;
    return _d(c);
  }
  @override
  Future<FollowUpSequence> followUpSequence() => _d(const FollowUpSequence());
  @override
  Future<List<FollowUpState>> followUpStates() => _d(const [FollowUpState('l1', 1, 3), FollowUpState('l2', 2, 3, StopReason.guestReplied)]);
  @override
  Future<EscalationConfig> escalation() => _d(const EscalationConfig());
  @override
  Future<ResponseScore> responseScore({int days = 30}) => _d(ResponseScore(
      pctReplied: .78, pctFollowedUp: .52, conversion: .22, medianFirstResponse: const Duration(minutes: 47),
      missedLeads: 11, avgBookingValueInr: 14000, trend: [for (var i = 0; i < days; i++) 55 + (i % 7) * 2.0 + i / 3]));
  @override
  Future<List<Segment>> segments() => _d(const [
        Segment(id: 's1', name: 'All opted-in guests', optIn: true),
        Segment(id: 's2', name: 'Birthdays this month', birthdayThisMonth: true),
        Segment(id: 's3', name: 'Pune families', city: 'Pune', tag: 'family'),
      ]);
  @override
  Future<List<Festival>> festivals() => _d([
        Festival('Christmas and New Year', DateTime(2026, 12, 25)),
        Festival('Republic Day long weekend', DateTime(2027, 1, 26)),
        Festival('Holi', DateTime(2027, 3, 22)),
        Festival('Summer vacation', DateTime(2027, 5, 1)),
        Festival('Monsoon getaways', DateTime(2027, 7, 1)),
        Festival('Diwali', DateTime(2027, 10, 29)),
      ]);
  @override
  Future<List<Campaign>> campaigns() => _d(List.of(_campaigns));
  @override
  Future<Campaign> scheduleCampaign(Campaign c) {
    _campaigns.add(c);
    return _d(c);
  }
  @override
  Future<List<Referral>> referrals() => _d(List.of(_refs));
  @override
  Future<Referral> markRewardGiven(String code) {
    final i = _refs.indexWhere((r) => r.code == code);
    final r = _refs[i];
    return _d(_refs[i] = Referral(guestId: r.guestId, guestName: r.guestName, code: r.code, reward: r.reward, leads: r.leads, rewardGiven: true));
  }
  @override
  Future<List<AgentCall>> agentCalls() => _d([
        AgentCall('Rahul Mehta', CallOutcome.interested, 'Wants 20–22 Dec, will confirm tonight', _now.subtract(const Duration(hours: 2))),
        AgentCall('Karan Joshi', CallOutcome.notReachable, 'Tried twice', _now.subtract(const Duration(hours: 5))),
        AgentCall('Neha Rao', CallOutcome.booked, 'Booked directly with owner for 2 nights', _now.subtract(const Duration(days: 1))),
      ]);
  @override
  Future<void> sendAgentInstruction(String text) => _d(null);
  @override
  Future<Campaign> approveCampaign(String id) {
    final i = _campaigns.indexWhere((c) => c.id == id);
    final c = _campaigns[i];
    return _d(_campaigns[i] = Campaign(id: c.id, name: c.name, segmentId: c.segmentId, templateName: c.templateName,
        creative: c.creative, scheduledAt: c.scheduledAt, status: CampaignStatus.scheduled));
  }
}

final engagementApiProvider = Provider<EngagementApi>((_) => useRealApi ? HttpEngagementApi() : MockEngagementApi());
final autoRepliesProvider = FutureProvider((ref) => ref.watch(engagementApiProvider).autoReplies());
final followUpSequenceProvider = FutureProvider((ref) => ref.watch(engagementApiProvider).followUpSequence());
final followUpStatesProvider = FutureProvider((ref) => ref.watch(engagementApiProvider).followUpStates());
final escalationProvider = FutureProvider((ref) => ref.watch(engagementApiProvider).escalation());
final scoreDaysProvider = StateProvider<int>((_) => 30);
final responseScoreProvider = FutureProvider((ref) => ref.watch(engagementApiProvider).responseScore(days: ref.watch(scoreDaysProvider)));
final segmentsProvider = FutureProvider((ref) => ref.watch(engagementApiProvider).segments());
final festivalsProvider = FutureProvider((ref) => ref.watch(engagementApiProvider).festivals());
final campaignsProvider = FutureProvider((ref) => ref.watch(engagementApiProvider).campaigns());
final referralsProvider = FutureProvider((ref) => ref.watch(engagementApiProvider).referrals());
final agentCallsProvider = FutureProvider((ref) => ref.watch(engagementApiProvider).agentCalls());
