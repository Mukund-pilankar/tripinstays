import 'package:flutter/material.dart';

class PlansScreen extends StatelessWidget {
  const PlansScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Plans')),
        body: ListView(children: const [
          ListTile(title: Text('Free'), subtitle: Text('1 property, leads CRM')),
          ListTile(title: Text('Pro'), subtitle: Text('WhatsApp inbox, quick replies, calendar')),
          ListTile(title: Text('Business'), subtitle: Text('Up to 5 numbers, team inbox, Premium Showcase')),
        ]),
      );
}
