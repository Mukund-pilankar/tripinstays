import 'package:go_router/go_router.dart';
import '../features/automations/presentation/automations_screen.dart';
import '../features/engagement/presentation/engagement_screens.dart';
import '../features/engagement/presentation/growth_screens.dart';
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
];
