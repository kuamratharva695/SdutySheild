import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../features/achievements_screen.dart';
import '../../features/auth_screens.dart';
import '../../features/blocked_screen.dart';
import '../../features/blocker_screens.dart';
import '../../features/home_screen.dart';
import '../../features/milestone_screen.dart';
import '../../features/paywall_screen.dart';
import '../../features/perm_screens.dart';
import '../../features/quiz_screens.dart';
import '../../features/schedule_screen.dart';
import '../../features/settings_screen.dart';

// Order: 01 Splash -> 02 Focus -> 03 Login -> 04 Radar -> 05.. quiz -> permissions -> gift -> PRO -> Home
final routerProvider = Provider<GoRouter>((ref) => GoRouter(
      initialLocation: '/splash',
      routes: [
        GoRoute(path: '/splash', builder: (_, __) => const SplashScreen()),
        GoRoute(path: '/intro', builder: (_, __) => const IntroScreen()),
        GoRoute(path: '/login', builder: (_, __) => const LoginScreen()),
        GoRoute(path: '/email', builder: (_, __) => const EmailAuthScreen()),
        GoRoute(path: '/radar', builder: (_, __) => const RadarScreen()),
        GoRoute(path: '/quiz/:i', builder: (_, s) => QuizScreen(index: int.tryParse(s.pathParameters['i'] ?? '0') ?? 0)),
        GoRoute(path: '/perm/guide', builder: (_, __) => const PopupGuideScreen()),
        GoRoute(path: '/perm/:step', builder: (_, s) => PermStepScreen(step: s.pathParameters['step'] ?? 'usage')),
        GoRoute(path: '/gift', builder: (_, __) => const GiftScreen()),
        GoRoute(path: '/pro', builder: (_, __) => const PaywallScreen()),
        GoRoute(path: '/home', builder: (_, __) => const HomeScreen()),
        GoRoute(path: '/achievements', builder: (_, __) => const AchievementsScreen()),
        GoRoute(path: '/settings', builder: (_, __) => const SettingsScreen()),
        GoRoute(path: '/milestone', builder: (_, __) => const MilestoneScreen()),
        GoRoute(path: '/blocked', builder: (_, s) => BlockedScreen(app: s.uri.queryParameters['app'] ?? 'YouTube')),
        GoRoute(path: '/apps', builder: (_, __) => const AppsScreen()),
        GoRoute(path: '/websites', builder: (_, __) => const WebsitesScreen()),
        GoRoute(path: '/schedule', builder: (_, __) => const ScheduleScreen()),
      ],
    ));
