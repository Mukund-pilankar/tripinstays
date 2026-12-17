import 'package:tripinstays_owner/app/theme.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../core/api/api_service.dart';
import '../../../core/widgets/async_list.dart';
import '../../../core/widgets/locked_feature.dart';
import '../../../core/plans/plan_gating.dart';
import '../../plans/domain/add_on.dart';
import '../../phase2_providers.dart';
import '../domain/automation.dart';

const automationsRequirement = FeatureRequirement(
  minPlan: BasePlan.pro,
  anyAddOn: AddOnIds.engageOrAbove,
  title: 'Automations need Engage',
  benefit: 'Reply to every lead instantly and follow up automatically, even when you are busy.',
);

/// Automations run on the server; the app configures them and shows the run log.
class AutomationsScreen extends StatelessWidget {
  const AutomationsScreen({super.key});
  @override
  Widget build(BuildContext context) => LockedFeature(
        requirement: automationsRequirement,
        child: AsyncScreen<List<AutomationRule>>(
          title: 'Automations',
          provider: automationsProvider,
          builder: (context, ref, rules) => ListView(children: [
            ListTile(leading: const Icon(Icons.history), title: const Text('Run log'), onTap: () => context.push('/automations/log')),
            for (final r in rules)
              SwitchListTile(
                title: Text(humanize(r.name)),
                subtitle: Text('${humanize(r.trigger.name)} · after ${r.delay.inMinutes} min · ${humanize(r.action.name)}'
                    '${r.templateName == null ? '' : ' (${r.templateName})'} · quiet ${r.quietStartHour}:00–${r.quietEndHour}:00'),
                value: r.enabled,
                onChanged: (_) async {
                  await ref.read(apiProvider).saveAutomation(r.toggled());
                  ref.invalidate(automationsProvider);
                },
              ),
          ]),
        ),
      );
}

class AutomationLogScreen extends StatelessWidget {
  const AutomationLogScreen({super.key});
  @override
  Widget build(BuildContext context) => AsyncScreen<List<AutomationRun>>(
        title: 'Run log',
        provider: automationRunsProvider,
        builder: (context, ref, runs) => ListView(children: [
          for (final r in runs)
            ListTile(
              title: Text('${r.guestName} · ${humanize(r.status.name)}'),
              subtitle: Text('${DateFormat.MMMd().add_jm().format(r.at)}${r.failReason == null ? '' : ' · ${r.failReason}'}'),
              leading: Icon(r.status == RunStatus.failed ? Icons.error_outline : Icons.check_circle_outline),
            ),
        ]),
      );
}
