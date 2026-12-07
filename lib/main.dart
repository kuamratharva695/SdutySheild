import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'core/config/env.dart';
import 'core/providers.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'services/blocker_service.dart';
import 'services/notification_service.dart';
import 'services/push_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Env.load();
  final prefs = await SharedPreferences.getInstance();
  await NotificationService.init();
  await PushService.init();
  runApp(ProviderScope(overrides: [prefsProvider.overrideWithValue(prefs)], child: const StudyLockApp()));
}

class StudyLockApp extends ConsumerStatefulWidget {
  const StudyLockApp({super.key});
  @override
  ConsumerState<StudyLockApp> createState() => _S();
}

class _S extends ConsumerState<StudyLockApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Blocker.setRouteHandler((r) => ref.read(routerProvider).go(r));
    Future.delayed(const Duration(seconds: 3), () async {
      final r = await Blocker.getLaunchRoute();
      if (r != null && r.isNotEmpty && ref.read(prefsProvider).getString('token') != null) ref.read(routerProvider).go(r);
      _syncBlockedLog();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) _syncBlockedLog();
  }

  /// Native blocks (YouTube/Instagram... "Stay in Focus" popup) are queued on the phone and uploaded here.
  Future<void> _syncBlockedLog() async {
    if (ref.read(prefsProvider).getString('token') == null) return;
    final ev = await Blocker.drainBlockedLog();
    if (ev.isEmpty) return;
    try {
      await ref.read(repoProvider).logBlocked(ev);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) => MaterialApp.router(title: 'Study Lock', debugShowCheckedModeBanner: false, theme: AppTheme.dark(), routerConfig: ref.watch(routerProvider));
}
