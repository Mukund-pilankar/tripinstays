import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../app/theme.dart';

class GuideStep {
  final IconData icon;
  final String title, body;
  const GuideStep(this.icon, this.title, this.body);
}

/// The owner's main flow, shown once on first launch and any time from More > How to use the app.
const guideSteps = [
  GuideStep(Icons.waving_hand, 'Welcome to TripInStays Owner', 'Manage enquiries, WhatsApp chats, bookings and money in one place. TripInStays never takes a booking fee or commission.'),
  GuideStep(Icons.villa, 'Add your properties', 'Open More > My properties to add each property with photos, amenities, rules and price. New listings go live on tripinstays.com after a quick approval.'),
  GuideStep(Icons.chat, 'Connect your WhatsApp Business', 'In the web owner panel, open Messages and tap Connect WhatsApp Business. Keep using the WhatsApp Business app on your phone. Chats also show in Inbox here.'),
  GuideStep(Icons.person_add_alt_1, 'Every chat becomes a lead', 'A new guest who messages you is saved as a lead automatically. For older chats, open the chat and tap the person icon to save it as a lead.'),
  GuideStep(Icons.alarm, 'Never miss a follow-up', 'Set a follow-up date with a note and an optional auto WhatsApp message. See everything due under Leads > Follow-ups due.'),
  GuideStep(Icons.book_online, 'Record bookings and payments', 'When a guest confirms, tap Record booking. Add each advance or balance you receive. TripInStays only records it; guests pay you directly.'),
  GuideStep(Icons.calendar_month, 'See your occupancy', 'The occupancy calendar shows booked and free days for each property. Share free dates on WhatsApp in one tap.'),
  GuideStep(Icons.account_balance_wallet, 'Know your profit', 'Add expenses like cleaning, staff and electricity. Money shows what you collected, spent and earned each month.'),
];

const _seenKey = 'guide_seen_v1';
Future<bool> guideSeen() async => (await SharedPreferences.getInstance()).getBool(_seenKey) ?? false;
Future<void> markGuideSeen() async => (await SharedPreferences.getInstance()).setBool(_seenKey, true);

class GuideScreen extends StatefulWidget {
  const GuideScreen({super.key});
  @override
  State<GuideScreen> createState() => _G();
}

class _G extends State<GuideScreen> {
  final pc = PageController();
  int i = 0;

  Future<void> close() async {
    await markGuideSeen();
    if (mounted) context.canPop() ? context.pop() : context.go('/');
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final last = i == guideSteps.length - 1;
    return Scaffold(
      backgroundColor: Brand.bg,
      body: SafeArea(
        child: Column(children: [
          Align(alignment: Alignment.centerRight, child: Visibility(visible: !last, maintainSize: true, maintainAnimation: true, maintainState: true, child: TextButton(onPressed: close, child: const Text('Skip')))),
          Expanded(
            child: PageView(
              controller: pc,
              onPageChanged: (v) => setState(() => i = v),
              children: [
                for (final s in guideSteps)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 28),
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Container(
                        width: 120, height: 120,
                        decoration: BoxDecoration(color: Brand.surface, shape: BoxShape.circle, boxShadow: Brand.shadow),
                        child: Icon(s.icon, size: 56, color: Brand.navy),
                      ),
                      const SizedBox(height: 32),
                      Text(s.title, style: t.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800), textAlign: TextAlign.center),
                      const SizedBox(height: 14),
                      Text(s.body, style: t.textTheme.bodyLarge?.copyWith(color: Brand.muted, height: 1.5), textAlign: TextAlign.center),
                    ]),
                  ),
              ],
            ),
          ),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (var k = 0; k < guideSteps.length; k++)
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                margin: const EdgeInsets.all(4), height: 8, width: k == i ? 22 : 8,
                decoration: BoxDecoration(color: k == i ? Brand.navy : Brand.line, borderRadius: BorderRadius.circular(4)),
              ),
          ]),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 18, 24, 24),
            child: Row(children: [
              if (i > 0) TextButton(onPressed: () => pc.previousPage(duration: const Duration(milliseconds: 250), curve: Curves.easeOut), child: const Text('Back')),
              const Spacer(),
              FilledButton(
                onPressed: last ? close : () => pc.nextPage(duration: const Duration(milliseconds: 250), curve: Curves.easeOut),
                child: Text(last ? 'Get started' : 'Next'),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}
