import '../../guests/domain/guest.dart';

/// Per-property instant auto-reply config (Engage+).
class AutoReplyConfig {
  final String propertyId, propertyName, templateName, afterHoursTemplateName;
  final List<String> mediaIds;
  final int workStartHour, workEndHour;
  final bool enabled;
  const AutoReplyConfig({required this.propertyId, required this.propertyName, this.templateName = 'lead_auto_reply',
      this.afterHoursTemplateName = 'lead_auto_reply', this.mediaIds = const [], this.workStartHour = 9, this.workEndHour = 21, this.enabled = true});
  String templateFor(DateTime t) => t.hour >= workStartHour && t.hour < workEndHour ? templateName : afterHoursTemplateName;
  AutoReplyConfig toggled() => AutoReplyConfig(propertyId: propertyId, propertyName: propertyName, templateName: templateName,
      afterHoursTemplateName: afterHoursTemplateName, mediaIds: mediaIds, workStartHour: workStartHour, workEndHour: workEndHour, enabled: !enabled);
}

/// Follow-up sequence: up to 5 steps, stops on guest reply, manual owner reply, or Confirmed/Lost.
class FollowUpSequence {
  static const maxSteps = 5;
  final List<Duration> steps;
  const FollowUpSequence([this.steps = const [Duration(hours: 2), Duration(days: 1), Duration(days: 3)]]);
  bool get isValid => steps.isNotEmpty && steps.length <= maxSteps;
}

enum StopReason { guestReplied, ownerReplied, confirmed, lost }

class FollowUpState {
  final String leadId;
  final int sent, total;
  final StopReason? stoppedBy;
  const FollowUpState(this.leadId, this.sent, this.total, [this.stoppedBy]);
  String get label => stoppedBy != null ? 'Follow-ups stopped (${stoppedBy!.name})' : 'Follow-up $sent of $total sent';
}

/// Escalation ladder: assigned staff → manager → owner, each after [afterMinutes].
class EscalationConfig {
  final int afterMinutes;
  final bool callAlert; // placeholder for a future automated call
  const EscalationConfig({this.afterMinutes = 30, this.callAlert = false});
  String levelAt(Duration waited) {
    final m = waited.inMinutes ~/ afterMinutes;
    return m <= 0 ? 'none' : m == 1 ? 'staff' : m == 2 ? 'manager' : 'owner';
  }
}

class ResponseScore {
  final double pctReplied, pctFollowedUp, conversion;
  final Duration medianFirstResponse;
  final int missedLeads, avgBookingValueInr;
  final List<double> trend; // daily score, last 30/90 days
  const ResponseScore({required this.pctReplied, required this.pctFollowedUp, required this.conversion,
      required this.medianFirstResponse, required this.missedLeads, required this.avgBookingValueInr, this.trend = const []});
  int get estimatedLossInr => (missedLeads * conversion * avgBookingValueInr).round();
  int get score => ((pctReplied * 0.4 + pctFollowedUp * 0.3 + conversion * 0.3) * 100).round();
}

/// Saved guest filter.
class Segment {
  final String id, name;
  final String? propertyId, city, tag;
  final bool? optIn;
  final bool birthdayThisMonth;
  final int? lastStayWithinDays;
  const Segment({required this.id, required this.name, this.propertyId, this.city, this.tag, this.optIn, this.birthdayThisMonth = false, this.lastStayWithinDays});

  bool matches(Guest g, DateTime now) =>
      (propertyId == null || g.preferredPropertyId == propertyId) &&
      (city == null || g.city?.toLowerCase() == city!.toLowerCase()) &&
      (tag == null || g.tags.contains(tag)) &&
      (optIn == null || g.marketingOptIn == optIn) &&
      (!birthdayThisMonth || g.birthday?.month == now.month) &&
      (lastStayWithinDays == null || (g.lastStay != null && now.difference(g.lastStay!).inDays <= lastStayWithinDays!));
}

/// Marketing only reaches opted-in guests (DPDP).
List<Guest> campaignAudience(List<Guest> all, Segment s, DateTime now) =>
    all.where((g) => g.marketingOptIn && s.matches(g, now)).toList();

class Festival {
  final String name;
  final DateTime date;
  const Festival(this.name, this.date);
  DateTime get suggestedSend => date.subtract(const Duration(days: 18));
}

enum CampaignStatus { draft, awaitingApproval, scheduled, sent }

class Campaign {
  final String id, name, segmentId, templateName;
  final String? creative;
  final DateTime scheduledAt;
  final CampaignStatus status;
  final int sent, delivered, read, replied, leads, bookingsRecorded;
  const Campaign({required this.id, required this.name, required this.segmentId, required this.templateName, this.creative,
      required this.scheduledAt, this.status = CampaignStatus.draft, this.sent = 0, this.delivered = 0, this.read = 0,
      this.replied = 0, this.leads = 0, this.bookingsRecorded = 0});
}

class Referral {
  final String guestId, guestName, code, reward;
  final int leads;
  final bool rewardGiven;
  const Referral({required this.guestId, required this.guestName, required this.code, this.reward = '10% off next stay', this.leads = 0, this.rewardGiven = false});
}

enum CallOutcome { interested, notReachable, booked, notInterested }

class AgentCall {
  final String leadName, notes;
  final CallOutcome outcome;
  final DateTime at;
  const AgentCall(this.leadName, this.outcome, this.notes, this.at);
}

/// Staff roles; the TripInStays Agent only sees properties that bought Managed.
enum StaffRole { owner, manager, staff, tripInStaysAgent }

bool canAccessProperty(StaffRole role, String propertyId, {required Set<String> managedProperties, required Set<String> assigned}) =>
    switch (role) {
      StaffRole.owner || StaffRole.manager => true,
      StaffRole.staff => assigned.contains(propertyId),
      StaffRole.tripInStaysAgent => managedProperties.contains(propertyId),
    };
