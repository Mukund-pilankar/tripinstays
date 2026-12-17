import '../features/properties/properties_screens.dart';
import '../features/guide/guide_screen.dart';
import '../features/leads/presentation/followups.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../features/auth/presentation/login_screen.dart';
import '../features/dashboard/presentation/home_shell.dart';
import '../features/whatsapp/presentation/chat_screen.dart';
import '../features/whatsapp/presentation/numbers_screen.dart';
import '../features/plans/presentation/plans_screen.dart';
import 'phase2_routes.dart';

final authProvider = StateProvider<bool>((_) => const bool.fromEnvironment('SKIP_LOGIN'));

final routerProvider = Provider<GoRouter>((ref) {
  final loggedIn = ref.watch(authProvider);
  return GoRouter(
    initialLocation: '/',
    redirect: (_, s) {
      final atLogin = s.matchedLocation == '/login';
      if (!loggedIn && !atLogin) return '/login';
      if (loggedIn && atLogin) return '/';
      return null;
    },
    routes: [
      GoRoute(path: '/login', builder: (_, __) => const LoginScreen()),
      GoRoute(path: '/', builder: (_, __) => const HomeShell()),
      GoRoute(path: '/properties', builder: (_, __) => const MyPropertiesScreen()),
      GoRoute(path: '/properties/:id', builder: (_, s) => PropertyFormScreen(id: s.pathParameters['id']!)),
      GoRoute(path: '/guide', builder: (_, __) => const GuideScreen()),
      GoRoute(path: '/followups', builder: (_, __) => const FollowUpsScreen()),
      GoRoute(path: '/chat/:id', builder: (_, s) => ChatScreen(conversationId: s.pathParameters['id']!)),
      GoRoute(path: '/whatsapp/numbers', builder: (_, __) => const NumbersScreen()),
      GoRoute(path: '/plans', builder: (_, __) => const PlansScreen()),
      ...phase2Routes,
    ],
  );
});
