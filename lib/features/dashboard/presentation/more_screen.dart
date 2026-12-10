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
  MoreItem(Icons.book_online, 'Bookings', '/bookings'),
  MoreItem(Icons.calendar_month, 'Occupancy calendar', '/occupancy'),
  MoreItem(Icons.currency_rupee, 'Dues', '/dues'),
  MoreItem(Icons.receipt_long, 'Invoices', '/invoices'),
  MoreItem(Icons.near_me, 'Pre-arrival messages', '/pre-arrival'),
  MoreItem(Icons.cleaning_services, 'Operations and tasks', '/operations'),
  MoreItem(Icons.restaurant_menu, 'Food, kitchen and stock', '/food'),
  MoreItem(Icons.account_balance, 'Money and profit', '/money'),
  MoreItem(Icons.badge, 'Staff payouts', '/payouts'),
  MoreItem(Icons.price_check, 'Price breakdown', '/listing/price'),
  MoreItem(Icons.rule, 'House policies', '/listing/policies'),
  MoreItem(Icons.map, 'Location and parking', '/listing/location'),
  MoreItem(Icons.videocam, 'Video tours', '/listing/videos'),
  MoreItem(Icons.trending_up, 'Grow your bookings', '/growth'),
  MoreItem(Icons.verified, 'Trusted Host and badges', '/trust'),
  MoreItem(Icons.outdoor_grill, 'Add-ons and food', '/catalog'),
  MoreItem(Icons.room_service, 'Requests and orders', '/orders'),
  MoreItem(Icons.menu_book, 'Guidebook', '/guidebook'),
  MoreItem(Icons.star, 'Reviews', '/reviews'),
  MoreItem(Icons.loyalty, 'Repeat-guest offer', '/repeat-offer'),
  MoreItem(Icons.contacts, 'Guests', '/guests'),
  MoreItem(Icons.description, 'WhatsApp templates', '/templates'),
  MoreItem(Icons.account_balance_wallet, 'Message credits', '/credits'),
  MoreItem(Icons.bolt, 'Automations', '/automations'),
  MoreItem(Icons.reply_all, 'Instant auto-reply', '/engagement/auto-reply'),
  MoreItem(Icons.schedule_send, 'Follow-ups and escalation', '/engagement/follow-ups'),
  MoreItem(Icons.speed, 'Response score', '/engagement/score'),
  MoreItem(Icons.groups, 'Past guests', '/crm'),
  MoreItem(Icons.campaign, 'Campaigns', '/campaigns'),
  MoreItem(Icons.card_giftcard, 'Referrals', '/referrals'),
  MoreItem(Icons.support_agent, 'Managed services', '/managed'),
];

class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});
  @override
  Widget build(BuildContext context) => ListView(children: [
        for (final m in moreMenuItems) ListTile(leading: Icon(m.icon), title: Text(m.title), onTap: () => context.push(m.route)),
      ]);
}
