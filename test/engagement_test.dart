import 'package:flutter_test/flutter_test.dart';
import 'package:tripinstays_owner/features/engagement/domain/engagement.dart';
import 'package:tripinstays_owner/features/guests/domain/guest.dart';

void main() {
  final now = DateTime(2026, 12, 9);
  test('auto-reply picks after-hours template', () {
    const c = AutoReplyConfig(propertyId: 'p', propertyName: 'P', templateName: 'day', afterHoursTemplateName: 'night');
    expect(c.templateFor(DateTime(2026, 1, 1, 10)), 'day');
    expect(c.templateFor(DateTime(2026, 1, 1, 23)), 'night');
  });
  test('escalation ladder', () {
    const e = EscalationConfig();
    expect(e.levelAt(const Duration(minutes: 10)), 'none');
    expect(e.levelAt(const Duration(minutes: 35)), 'staff');
    expect(e.levelAt(const Duration(minutes: 65)), 'manager');
    expect(e.levelAt(const Duration(minutes: 95)), 'owner');
  });
  test('loss estimate', () {
    const s = ResponseScore(pctReplied: 1, pctFollowedUp: 1, conversion: .2, medianFirstResponse: Duration.zero, missedLeads: 10, avgBookingValueInr: 10000);
    expect(s.estimatedLossInr, 20000);
    expect(s.score, 76);
  });
  test('campaign audience only includes opted-in guests', () {
    final gs = [
      Guest(id: 'a', name: 'A', phone: '1', marketingOptIn: true, birthday: DateTime(1990, 12, 1)),
      Guest(id: 'b', name: 'B', phone: '2', birthday: DateTime(1990, 12, 2)),
    ];
    expect(campaignAudience(gs, const Segment(id: 's', name: 's', birthdayThisMonth: true), now).map((g) => g.id), ['a']);
  });
  test('agent sees only managed properties', () {
    expect(canAccessProperty(StaffRole.tripInStaysAgent, 'p1', managedProperties: {'p1'}, assigned: {}), isTrue);
    expect(canAccessProperty(StaffRole.tripInStaysAgent, 'p2', managedProperties: {'p1'}, assigned: {}), isFalse);
  });
  test('follow-up sequence max steps', () {
    expect(const FollowUpSequence().isValid, isTrue);
    expect(FollowUpSequence(List.filled(6, const Duration(hours: 1))).isValid, isFalse);
  });
}
