import 'package:tripinstays_owner/app/theme.dart';
import 'package:flutter/material.dart';
import '../../../core/widgets/async_list.dart';
import '../../phase2_providers.dart';
import '../domain/template.dart';

class TemplatesScreen extends StatelessWidget {
  const TemplatesScreen({super.key});
  @override
  Widget build(BuildContext context) => AsyncScreen<List<WaTemplate>>(
        title: 'WhatsApp templates',
        provider: templatesProvider,
        builder: (context, ref, ts) => ListView(children: [
          for (final t in ts)
            ExpansionTile(
              title: Text('${humanize(t.name)} (${t.language})'),
              subtitle: Text('${humanize(t.category.name)} · ${t.variableCount} variables'),
              trailing: Chip(label: Text(humanize(t.status.name))),
              children: [
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(t.preview(List.generate(t.variableCount, (i) => ['Rahul', 'Lonavala Villa', '20 Dec', '1 PM'][i % 4]))),
                ),
              ],
            ),
        ]),
      );
}
