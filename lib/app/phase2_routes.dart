import 'package:go_router/go_router.dart';
import '../features/automations/presentation/automations_screen.dart';
import '../features/engagement/presentation/engagement_screens.dart';
import '../features/engagement/presentation/growth_screens.dart';
import '../features/stays/presentation/bookings_screens.dart';
import '../features/stays/presentation/calendar_checkin_screens.dart';
import '../features/stays/presentation/stays_gate.dart';
import '../features/experience/presentation/listing_screens.dart';
import '../features/experience/presentation/stay_screens.dart';
import '../features/money/presentation/money_screens.dart';
import '../features/stays/presentation/stays_gate.dart' as sg;
import '../features/operations/presentation/ops_screen.dart';
import '../features/food/presentation/food_screen.dart';
import '../features/growth/presentation/growth_screen.dart';
import '../features/calsync/calsync.dart';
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
  GoRoute(path: '/listing/price', builder: (_, __) => const PriceBreakdownScreen()),
  GoRoute(path: '/listing/policies', builder: (_, __) => const PoliciesScreen()),
  GoRoute(path: '/listing/location', builder: (_, __) => const LocationScreen()),
  GoRoute(path: '/listing/videos', builder: (_, __) => const VideoToursScreen()),
  GoRoute(path: '/trust', builder: (_, __) => const TrustScreen()),
  GoRoute(path: '/catalog', builder: (_, __) => const CatalogScreen()),
  GoRoute(path: '/orders', builder: (_, __) => const OrdersScreen()),
  GoRoute(path: '/guidebook', builder: (_, __) => const GuidebookScreen()),
  GoRoute(path: '/deposit/:id', builder: (_, s) => DepositRefundScreen(bookingId: s.pathParameters['id']!)),
  GoRoute(path: '/reviews', builder: (_, __) => const ReviewsScreen()),
  GoRoute(path: '/repeat-offer', builder: (_, __) => const RepeatOfferScreen()),
  GoRoute(path: '/money', builder: (_, __) => const sg.ProOnly(child: MoneyScreen())),
  GoRoute(path: '/payouts', builder: (_, __) => const sg.ProOnly(child: PayoutsScreen())),
  GoRoute(path: '/operations', builder: (_, __) => const OpsScreen()),
  GoRoute(path: '/food', builder: (_, __) => const FoodScreen()),
  GoRoute(path: '/growth', builder: (_, __) => const GrowthScreen()),
  GoRoute(path: '/calendar-sync', builder: (_, __) => const CalendarSyncScreen()),
];
