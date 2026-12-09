enum Trigger { leadCreated, leadNoReply, bookingCreated, checkinDayMinusN, checkout, birthday, anniversary, stayAnniversary, festivalDate, balanceDue }
enum ActionType { sendTemplate, notifyStaff, assign, createTask, escalate }

class AutomationRule {
  final String id, name;
  final Trigger trigger;
  final Duration delay;
  final Map<String, String> conditions; // property, source, status, tag
  final ActionType action;
  final String? templateName;
  final int quietStartHour, quietEndHour; // default 21:00–09:00
  final bool enabled;
  const AutomationRule({required this.id, required this.name, required this.trigger, this.delay = Duration.zero,
      this.conditions = const {}, required this.action, this.templateName, this.quietStartHour = 21,
      this.quietEndHour = 9, this.enabled = true});

  AutomationRule toggled() => AutomationRule(id: id, name: name, trigger: trigger, delay: delay, conditions: conditions,
      action: action, templateName: templateName, quietStartHour: quietStartHour, quietEndHour: quietEndHour, enabled: !enabled);

  bool inQuietHours(DateTime t) => t.hour >= quietStartHour || t.hour < quietEndHour;
}

enum RunStatus { sent, delivered, read, replied, failed }

class AutomationRun {
  final String ruleId, guestName;
  final DateTime at;
  final RunStatus status;
  final String? failReason;
  const AutomationRun(this.ruleId, this.guestName, this.at, this.status, [this.failReason]);
}
