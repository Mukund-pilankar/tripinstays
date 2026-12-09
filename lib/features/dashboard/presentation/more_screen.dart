import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Menu entries; Phase 2 features add items to [moreMenuItems].
class MoreItem {
  final IconData icon;
  final String title, route;
  const MoreItem(this.icon, this.title, this.route);
}

const moreMenuItems = <MoreItem>[
  MoreItem(Icons.workspace_premium, 'Plans and add-ons', '/plans'),
  MoreItem(Icons.settings_phone, 'WhatsApp numbers', '/whatsapp/numbers'),
  MoreItem(Icons.contacts, 'Guests', '/guests'),
  MoreItem(Icons.description, 'WhatsApp templates', '/templates'),
  MoreItem(Icons.account_balance_wallet, 'Message credits', '/credits'),
  MoreItem(Icons.bolt, 'Automations', '/automations'),
];

class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});
  @override
  Widget build(BuildContext context) => ListView(children: [
        for (final m in moreMenuItems) ListTile(leading: Icon(m.icon), title: Text(m.title), onTap: () => context.push(m.route)),
      ]);
}
