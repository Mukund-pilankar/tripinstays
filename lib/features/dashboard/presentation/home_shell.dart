import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../leads/domain/lead.dart';
import '../../leads/presentation/leads_providers.dart';
import '../../leads/presentation/leads_screen.dart';
import '../../whatsapp/presentation/inbox_screen.dart';
import 'more_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});
  @override
  State<HomeShell> createState() => _S();
}

class _S extends State<HomeShell> {
  int i = 0;
  static const titles = ['Dashboard', 'Leads', 'Inbox', 'More'];
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(titles[i])),
        body: [const DashboardScreen(), const LeadsScreen(), const InboxScreen(), const MoreScreen()][i],
        bottomNavigationBar: NavigationBar(
          selectedIndex: i,
          onDestinationSelected: (v) => setState(() => i = v),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.dashboard), label: 'Home'),
            NavigationDestination(icon: Icon(Icons.people), label: 'Leads'),
            NavigationDestination(icon: Icon(Icons.chat), label: 'Inbox'),
            NavigationDestination(icon: Icon(Icons.menu), label: 'More'),
          ],
        ),
      );
}

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final leads = ref.watch(leadsProvider).valueOrNull ?? [];
    Widget tile(String label, int v) => Card(child: ListTile(title: Text('$v'), subtitle: Text(label)));
    return ListView(padding: const EdgeInsets.all(12), children: [
      tile('New leads', leads.where((l) => l.status == LeadStatus.fresh).length),
      tile('Follow-ups due', leads.where((l) => l.status == LeadStatus.followUp).length),
      tile('Confirmed', leads.where((l) => l.status == LeadStatus.confirmed).length),
    ]);
  }
}
