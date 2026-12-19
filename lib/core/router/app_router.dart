import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../features/achievements_screen.dart';
import '../../features/auth_screens.dart';
import '../../features/blocked_screen.dart';
import '../../features/blocker_screens.dart';
import '../../features/full_clock.dart';
import '../../features/home_screen.dart';
import '../../features/milestone_screen.dart';
import '../../features/paywall_screen.dart';
import '../../features/perm_screens.dart';
import '../../features/quiz_screens.dart';
import '../../features/slides_screens.dart';
import '../../features/schedule_screen.dart';
import '../../features/settings_screen.dart';

// Order: 01 Splash -> 02 Focus -> 03 Login -> 04 Radar -> 05.. quiz -> permissions -> gift -> PRO -> Home
final routerProvider = Provider<GoRouter>((ref) => GoRouter(
      initialLocation: '/splash',
      routes: [
        GoRoute(path: '/splash', builder: (_, __) => const SplashScreen()),
        GoRoute(path: '/coach', builder: (_, __) => const CoachScreen()),
        GoRoute(path: '/slides/:i', builder: (_, s) => SlideScreen(key: ValueKey('slide_${s.pathParameters['i']}'), index: int.tryParse(s.pathParameters['i'] ?? '0') ?? 0)),
        GoRoute(path: '/email', builder: (_, __) => const EmailAuthScreen()),
        GoRoute(path: '/radar', builder: (_, __) => const RadarScreen()),
        GoRoute(path: '/quiz/:i', builder: (_, s) => QuizScreen(key: ValueKey('quiz_${s.pathParameters['i']}'), index: int.tryParse(s.pathParameters['i'] ?? '0') ?? 0)),
        GoRoute(path: '/timerstyle', builder: (_, __) => const TimerStyleScreen()),
        GoRoute(path: '/perm/fix', builder: (_, __) => const RestrictedGuideScreen()),
        GoRoute(path: '/permissions', builder: (_, s) => PermissionWizardScreen(setup: s.uri.queryParameters['setup'] == '1')),
        GoRoute(path: '/perm/guide', builder: (_, __) => const PopupGuideScreen()),
        GoRoute(path: '/perm/:step', builder: (_, s) => PermStepScreen(key: ValueKey('perm_${s.pathParameters['step']}'), step: s.pathParameters['step'] ?? 'usage')),
        GoRoute(path: '/widget', builder: (_, __) => const WidgetAddScreen()),
        GoRoute(path: '/gift', builder: (_, __) => const GiftScreen()),
        GoRoute(path: '/suspended', builder: (_, __) => const SuspendedScreen()),
        GoRoute(path: '/pro', builder: (_, s) => PaywallScreen(onboarding: s.uri.queryParameters['from'] == 'gift')),
        GoRoute(path: '/pickapps', builder: (_, __) => const AppsScreen(onboarding: true)),
        GoRoute(path: '/home', builder: (_, __) => const HomeScreen()),
        GoRoute(path: '/clock', builder: (_, __) => const FullClockScreen()),
        GoRoute(path: '/achievements', builder: (_, __) => const AchievementsScreen()),
        GoRoute(path: '/settings', builder: (_, __) => const SettingsScreen()),
        GoRoute(path: '/milestone', builder: (_, __) => const MilestoneScreen()),
        GoRoute(path: '/blocked', builder: (_, s) => BlockedScreen(app: s.uri.queryParameters['app'] ?? 'YouTube')),
        GoRoute(path: '/apps', builder: (_, __) => const AppsScreen()),
        GoRoute(path: '/websites', builder: (_, __) => const WebsitesScreen()),
        GoRoute(path: '/schedule', builder: (_, __) => const ScheduleScreen()),
      ],
    ));