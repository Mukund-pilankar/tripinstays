import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/widgets/async_list.dart';
import '../../../core/widgets/locked_feature.dart';
import '../data/engagement_api.dart';
import '../domain/engagement.dart';
import 'gates.dart';

final _inr = NumberFormat.decimalPattern('en_IN');

/// 1. Instant auto-reply per property.
class AutoReplyScreen extends StatelessWidget {
  const AutoReplyScreen({super.key});
  @override
  Widget build(BuildContext context) => LockedFeature(
        requirement: engageGate,
        child: AsyncScreen<List<AutoReplyConfig>>(
          title: 'Instant auto-reply',
          provider: autoRepliesProvider,
          builder: (context, ref, cs) => ListView(children: [
            const ListTile(subtitle: Text('Sent within seconds of a new portal lead or WhatsApp chat: greeting, photos, starting rates, availability link and "Reply YES for a call back".')),
            for (final c in cs)
              SwitchListTile(
                title: Text(c.propertyName),
                subtitle: Text('${c.templateName} (${c.workStartHour}:00–${c.workEndHour}:00), after hours ${c.afterHoursTemplateName} · ${c.mediaIds.length} photos'),
                value: c.enabled,
                onChanged: (_) async {
                  await ref.read(engagementApiProvider).saveAutoReply(c.toggled());
                  ref.invalidate(autoRepliesProvider);
                },
              ),
          ]),
        ),
      );
}

/// 2 + 3. Follow-up sequence and missed-lead escalation.
class FollowUpsScreen extends ConsumerWidget {
  const FollowUpsScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final seq = ref.watch(followUpSequenceProvider).valueOrNull;
    final states = ref.watch(followUpStatesProvider).valueOrNull ?? [];
    final esc = ref.watch(escalationProvider).valueOrNull;
    String fmt(Duration d) => d.inDays > 0 ? '+${d.inDays} day' : '+${d.inHours} h';
    return LockedFeature(
      requirement: engageGate,
      child: Scaffold(
        appBar: AppBar(title: const Text('Follow-ups and escalation')),
        body: ListView(children: [
          ListTile(
            title: const Text('Follow-up sequence'),
            subtitle: Text('${seq?.steps.map(fmt).join(', ') ?? ''} (max ${FollowUpSequence.maxSteps} steps). Stops when the guest or you reply, or the lead is Confirmed or Lost.'),
          ),
          for (final s in states) ListTile(dense: true, leading: const Icon(Icons.schedule_send), title: Text('Lead ${s.leadId}'), subtitle: Text(s.label)),
          const Divider(),
          ListTile(
            title: const Text('Missed-lead escalation'),
            subtitle: Text('No reply or call in ${esc?.afterMinutes ?? 30} min: notify assigned staff, then manager, then owner.'),
          ),
          SwitchListTile(title: const Text('Automated call alert (coming soon)'), value: esc?.callAlert ?? false, onChanged: null),
        ]),
      ),
    );
  }
}

/// 4. Response score: teaser for everyone, full view with Engage.
class ResponseScoreScreen extends ConsumerWidget {
  const ResponseScoreScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final days = ref.watch(scoreDaysProvider);
    return AsyncScreen<ResponseScore>(
      title: 'Response score',
      provider: responseScoreProvider,
      builder: (context, ref, s) => ListView(padding: const EdgeInsets.all(12), children: [
        Card(
          child: ListTile(
            title: Text('${s.score}/100', style: Theme.of(context).textTheme.headlineMedium),
            subtitle: Text('You missed ${s.missedLeads} leads this month. At your average booking value that is about ₹${_inr.format(s.estimatedLossInr)} lost.'),
          ),
        ),
        SizedBox(
          height: 420,
          child: LockedFeature(
            requirement: engageGate,
            child: Column(children: [
              ListTile(dense: true, title: const Text('Leads replied'), trailing: Text('${(s.pctReplied * 100).round()}%')),
              ListTile(dense: true, title: const Text('Median first response'), trailing: Text('${s.medianFirstResponse.inMinutes} min')),
              ListTile(dense: true, title: const Text('Followed up'), trailing: Text('${(s.pctFollowedUp * 100).round()}%')),
              ListTile(dense: true, title: const Text('Lead to confirmed'), trailing: Text('${(s.conversion * 100).round()}%')),
              SegmentedButton<int>(
                segments: const [ButtonSegment(value: 30, label: Text('30 days')), ButtonSegment(value: 90, label: Text('90 days'))],
                selected: {days},
                onSelectionChanged: (v) => ref.read(scoreDaysProvider.notifier).state = v.first,
              ),
              Expanded(child: Padding(padding: const EdgeInsets.all(12), child: CustomPaint(painter: _TrendPainter(s.trend, Theme.of(context).colorScheme.primary), size: Size.infinite))),
            ]),
          ),
        ),
      ]),
    );
  }
}

class _TrendPainter extends CustomPainter {
  final List<double> data;
  final Color color;
  _TrendPainter(this.data, this.color);
  @override
  void paint(Canvas c, Size s) {
    if (data.length < 2) return;
    final p = Path();
    for (var i = 0; i < data.length; i++) {
      final pt = Offset(s.width * i / (data.length - 1), s.height * (1 - data[i] / 100));
      i == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy);
    }
    c.drawPath(p, Paint()..color = color..strokeWidth = 2..style = PaintingStyle.stroke);
  }
  @override
  bool shouldRepaint(covariant _TrendPainter o) => o.data != data;
}
