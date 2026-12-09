import 'package:flutter_test/flutter_test.dart';
import 'package:tripinstays_owner/core/plans/plan_gating.dart';
import 'package:tripinstays_owner/features/automations/domain/automation.dart';
import 'package:tripinstays_owner/features/credits/domain/credits.dart';
import 'package:tripinstays_owner/features/guests/domain/guest.dart';
import 'package:tripinstays_owner/features/plans/domain/add_on.dart';
import 'package:tripinstays_owner/features/templates/domain/template.dart';

void main() {
  test('gating needs base plan and add-on', () {
    const req = FeatureRequirement(minPlan: BasePlan.pro, anyAddOn: AddOnIds.engageOrAbove, title: '', benefit: '');
    expect(req.isMet(const Subscription(BasePlan.pro)), isFalse);
    expect(req.isMet(const Subscription(BasePlan.pro, {'grow'})), isTrue);
    expect(req.isMet(const Subscription(BasePlan.free, {'grow'})), isFalse);
  });
  test('phone normalisation and STOP', () {
    expect(normalizePhone('98200 00003'), '+919820000003');
    expect(isOptOutReply(' Stop '), isTrue);
    expect(isOptOutReply('stop by at 5'), isFalse);
  });
  test('merge requires both opt-ins', () {
    const a = Guest(id: 'a', name: 'A', phone: 'p', marketingOptIn: true, lifetimeStays: 1);
    const b = Guest(id: 'b', name: 'B', phone: 'p', lifetimeStays: 2);
    final m = mergeGuestRecords(a, b);
    expect(m.lifetimeStays, 3);
    expect(m.marketingOptIn, isFalse);
  });
  test('marketing templates include opt-out', () {
    for (final t in starterTemplates.where((t) => t.$2 == TemplateCategory.marketing)) {
      expect(t.$3.contains('STOP'), isTrue);
      expect(t.$4.contains('STOP'), isTrue);
    }
  });
  test('credits and quiet hours', () {
    expect(canAfford(const CreditWallet(10, []), const CreditPricing().estimate(recipients: 11, marketing: true)), isFalse);
    const r = AutomationRule(id: 'x', name: 'x', trigger: Trigger.birthday, action: ActionType.sendTemplate);
    expect(r.inQuietHours(DateTime(2026, 1, 1, 22)), isTrue);
    expect(r.inQuietHours(DateTime(2026, 1, 1, 12)), isFalse);
  });
}
