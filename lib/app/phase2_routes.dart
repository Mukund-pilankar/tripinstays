import 'package:go_router/go_router.dart';
import '../features/automations/presentation/automations_screen.dart';
import '../features/engagement/presentation/engagement_screens.dart';
import '../features/engagement/presentation/growth_screens.dart';
import '../features/stays/presentation/bookings_screens.dart';
import '../features/stays/presentation/calendar_checkin_screens.dart';
import '../features/stays/presentation/stays_gate.dart';
import '../features/credits/presentation/credits_screen.dart';
import '../features/guests/presentation/guests_screen.dart';
import '../features/templates/presentation/templates_screen.dart';

/// Phase 2 feature routes.
final List<RouteBase> phase2Routes = [
  GoRoute(path: '/guests', builder: (_, __) => const GuestsScreen()),
  GoRoute(path: '/guests/merge', builder: (_, __) => const MergeGuestsScreen()),
  GoRoute(path: '/templates', builder: (_, __) => const TemplatesScreen()),
  GoRoute(path: '/credits', builder: (_, __) => const CreditsScreen()),
  GoRoute(path: '/automations', builder: (_, __) => const AutomationsScreen()),
  GoRoute(path: '/automations/log', builder: (_, __) => const AutomationLogScreen()),
  GoRoute(path: '/engagement/auto-reply', builder: (_, __) => const AutoReplyScreen()),
  GoRoute(path: '/engagement/follow-ups', builder: (_, __) => const FollowUpsScreen()),
  GoRoute(path: '/engagement/score', builder: (_, __) => const ResponseScoreScreen()),
  GoRoute(path: '/crm', builder: (_, __) => const GuestCrmScreen()),
  GoRoute(path: '/campaigns', builder: (_, __) => const CampaignsScreen()),
  GoRoute(path: '/referrals', builder: (_, __) => const ReferralsScreen()),
  GoRoute(path: '/managed', builder: (_, __) => const ManagedScreen()),
  GoRoute(path: '/bookings', builder: (_, __) => const BookingsScreen()),
  GoRoute(path: '/bookings/new', builder: (_, s) => NewBookingScreen(leadId: s.uri.queryParameters['leadId'])),
  GoRoute(path: '/bookings/:id', builder: (_, s) => BookingDetailScreen(id: s.pathParameters['id']!)),
  GoRoute(path: '/occupancy', builder: (_, __) => const ProOnly(child: OccupancyCalendarScreen())),
  GoRoute(path: '/dues', builder: (_, __) => const DuesScreen()),
  GoRoute(path: '/invoices', builder: (_, __) => const ProOnly(child: InvoicesScreen())),
  GoRoute(path: '/checkin/:id', builder: (_, s) => ProOnly(child: CheckInScreen(bookingId: s.pathParameters['id']!))),
  GoRoute(path: '/pre-arrival', builder: (_, __) => const ProOnly(child: PreArrivalScreen())),
];
