import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'core/config/env.dart';
import 'core/providers.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'services/blocker_service.dart';
import 'services/notification_service.dart';
import 'services/push_service.dart';
import 'services/voice_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(statusBarColor: Colors.transparent, systemNavigationBarColor: Colors.transparent, statusBarIconBrightness: Brightness.light, systemNavigationBarIconBrightness: Brightness.light));
  await Env.load();
  final prefs = await SharedPreferences.getInstance();
  await NotificationService.init();
  await PushService.init();
  await Voice.init(prefs);
  runApp(ProviderScope(overrides: [prefsProvider.overrideWithValue(prefs)], child: const StudyShieldApp()));
}

class StudyShieldApp extends ConsumerStatefulWidget {
  const StudyShieldApp({super.key});
  @override
  ConsumerState<StudyShieldApp> createState() => _S();
}

class _S extends ConsumerState<StudyShieldApp> with WidgetsBindingObserver {
  Timer? _blockedRetry;
  int _blockedBackoffSeconds = 30;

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
    _blockedRetry = Timer.periodic(const Duration(seconds: 30), (_) => _syncBlockedLog());
  }

  @override
  void dispose() {
    _blockedRetry?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) {
      _syncBlockedLog();
      _checkSuspended();
    }
  }

  /// If the admin suspended this user while the app was in the background, show the suspended screen right away.
  Future<void> _checkSuspended() async {
    final p = ref.read(prefsProvider);
    if (p.getString('token') == null) return;
    try {
      await ref.read(repoProvider).me();
    } catch (_) {}
    if (p.getBool('suspended') == true) ref.read(routerProvider).go('/suspended');
  }

  /// Native blocks (YouTube/Instagram... "Stay in Focus" popup) are queued on the phone and uploaded here.
  Future<void> _syncBlockedLog() async {
    if (ref.read(prefsProvider).getString('token') == null) return;
    final ev = await Blocker.peekBlockedLog();
    if (ev.isEmpty) return;
    try {
      await ref.read(repoProvider).logBlocked(ev);
      await Blocker.acknowledgeBlockedLog(ev.map((e) => e['id']?.toString()).whereType<String>().toList());
      _blockedBackoffSeconds = 30;
      _blockedRetry?.cancel();
      _blockedRetry = Timer.periodic(Duration(seconds: _blockedBackoffSeconds), (_) => _syncBlockedLog());
    } catch (_) {
      _blockedBackoffSeconds = (_blockedBackoffSeconds * 2).clamp(30, 600).toInt();
      _blockedRetry?.cancel();
      _blockedRetry = Timer.periodic(Duration(seconds: _blockedBackoffSeconds), (_) => _syncBlockedLog());
    }
  }

  @override
  Widget build(BuildContext context) => MaterialApp.router(title: 'Study Shield', debugShowCheckedModeBanner: false, theme: AppTheme.dark(), routerConfig: ref.watch(routerProvider));
}
