import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/blocker_service.dart';
import '../services/payment_service.dart';
import '../services/timer_service.dart';
import '../services/push_service.dart';
import 'config/app_config.dart';
import 'config/env.dart';
import 'data/local_db.dart';
import 'data/repository.dart';
import 'network/api_service.dart';
import 'network/mock_api_service.dart';

final prefsProvider = Provider<SharedPreferences>((_) => throw UnimplementedError());
final apiProvider = Provider<ApiService>((ref) {
  final p = ref.watch(prefsProvider);
  return USE_MOCK_API ? MockApiService(p) : RealApiService(p);
});
final localDbProvider = Provider((ref) => LocalDb(ref.watch(prefsProvider)));
final repoProvider = Provider((ref) => Repository(ref.watch(apiProvider), ref.watch(localDbProvider), ref.watch(prefsProvider)));
final paymentProvider = Provider((ref) => PaymentService(ref.watch(repoProvider)));

// ---------- Auth ----------
class AuthNotifier extends StateNotifier<Map<String, dynamic>?> {
  final Ref ref;
  AuthNotifier(this.ref) : super(null);
  Repository get _r => ref.read(repoProvider);

  Future<bool> restore() async {
    if (ref.read(prefsProvider).getString('token') == null) return false;
    try {
      state = await _r.me();
      PushService.registerToken(_r);
      return true;
    } catch (_) {
      return false;
    }
  }

  void _signedIn() {
    ref.read(prefsProvider).remove('logged_out');
    PushService.registerToken(_r);
  }

  Future<void> login(String e, String p) async {
    state = await _r.login(e, p);
    _signedIn();
  }

  Future<void> register(String n, String e, String p) async {
    state = await _r.register(n, e, p);
    _signedIn();
  }

  Future<void> guest() async {
    state = await _r.guest();
    _signedIn();
  }

  /// Right after a reinstall: log in by itself so the user does not repeat sign-up and set-up.
  ///  1. a Gmail that already used this app (silent Google sign-in; the server finds the old account by e-mail)
  ///  2. the guest account of this phone (stable phone id)
  /// Returns false when nothing is found: the normal login screen opens (a new Gmail simply creates a new account).
  Future<bool> autoLogin() async {
    if (USE_MOCK_API) return false;
    final prefs = ref.read(prefsProvider);
    if (prefs.getBool('logged_out') == true) return false; // the user logged out on purpose
    try {
      if (Env.googleWebClientId.isNotEmpty) {
        final acc = await GoogleSignIn(scopes: ['email'], serverClientId: Env.googleWebClientId).signInSilently(suppressErrors: true);
        final token = acc == null ? null : (await acc.authentication).idToken;
        if (token != null) {
          state = await _r.google(token);
          _signedIn();
          return true;
        }
      }
    } catch (_) {}
    try {
      state = await _r.guest(restoreOnly: true);
      _signedIn();
      return true;
    } catch (_) {}
    return false;
  }

  Future<void> google() async {
    String? token;
    if (USE_MOCK_API) {
      token = 'mock-google-id-token';
    } else {
      if (Env.googleWebClientId.isEmpty) throw ApiException('Set GOOGLE_WEB_CLIENT_ID in .env');
      final acc = await GoogleSignIn(scopes: ['email'], serverClientId: Env.googleWebClientId).signIn();
      if (acc == null) throw ApiException('Google sign-in cancelled');
      token = (await acc.authentication).idToken;
      if (token == null) throw ApiException('Google idToken missing. Configure OAuth client in Google Cloud.');
    }
    state = await _r.google(token);
    _signedIn();
  }

  Future<void> updateProfile(String name, String photo) async {
    state = await _r.updateProfile(name, photo);
  }

  /// [anotherGmail]: the user wants to sign in with a different Gmail / create a new account next, so the Google picker must show.
  Future<void> logout({bool anotherGmail = false}) async {
    await Blocker.stopBlocking(force: false);
    try {
      final g = GoogleSignIn();
      await g.signOut();
      if (anotherGmail) await g.disconnect();
    } catch (_) {}
    await _r.logout();
    final p = ref.read(prefsProvider);
    await p.setBool('logged_out', true);
    if (anotherGmail) await p.setBool('open_welcome', true);
    state = null;
  }

  Future<void> deleteAccount() async {
    await _r.deleteAccount();
    state = null;
  }
}

final authProvider = StateNotifierProvider<AuthNotifier, Map<String, dynamic>?>((ref) => AuthNotifier(ref));

// ---------- Data ----------
final statsProvider = FutureProvider.autoDispose((ref) => ref.read(repoProvider).stats());
final historyProvider = FutureProvider.autoDispose((ref) => ref.read(repoProvider).history(35));
final schedulesProvider = FutureProvider.autoDispose((ref) async {
  final l = await ref.read(repoProvider).schedules();
  await Blocker.saveSchedules(l);
  return l;
});
final roomsProvider = FutureProvider.autoDispose((ref) => ref.read(repoProvider).rooms());
final leaderboardProvider = FutureProvider.autoDispose.family<List<Map<String, dynamic>>, String>((ref, f) => ref.read(repoProvider).leaderboard(f));
final subscriptionProvider = FutureProvider.autoDispose((ref) => ref.read(paymentProvider).getProStatus());
final installedAppsProvider = FutureProvider<List<AppInfo>>((ref) => Blocker.getInstalledApps());
final isProProvider = Provider.autoDispose<bool>((ref) => ref.watch(subscriptionProvider).valueOrNull?['isPro'] == true);

/// Error text the server / timer returns when a FREE user tries a PRO-only feature (Strict mode). The UI then opens the Upgrade screen.
const kProRequired = 'PRO_REQUIRED';

/// Message from a background step of the timer (for example the server refused Strict mode after it was switched on).
/// Home / Settings show it as a toast, or open the Upgrade screen when it is [kProRequired].
final timerNoticeProvider = StateProvider<String?>((ref) => null);

/// Waits for the subscription check, so a PRO user is never sent to the Upgrade screen by mistake.
Future<bool> userIsPro(WidgetRef ref) async {
  final cur = ref.read(subscriptionProvider).valueOrNull; // already loaded: answer at once, no waiting
  if (cur != null) return cur['isPro'] == true;
  try {
    return (await ref.read(subscriptionProvider.future))['isPro'] == true;
  } catch (_) {
    return false;
  }
}

class BlocklistNotifier extends AsyncNotifier<Map<String, dynamic>> {
  @override
  Future<Map<String, dynamic>> build() async {
    final bl = await ref.read(repoProvider).getBlocklist();
    await syncNativeWith(await settingsOrNull(ref), bl);
    return bl;
  }

  Future<void> mutate(void Function(Map<String, dynamic>) f) async {
    final t = ref.read(timerProvider);
    if (t.running && t.strict) throw ApiException('Strict Lock ON: blocklist is locked until timer ends');
    final prev = state.value ?? defaultBlocklist();
    final cur = jsonDecode(jsonEncode(prev)) as Map<String, dynamic>;
    f(cur);
    final ex = cur['extra'] as Map<String, dynamic>;
    cur['reelsBlock'] = (ex['reels'] as Map).values.any((v) => v == true);
    cur['websiteBlock'] = (ex['websites'] as List).isNotEmpty;
    cur['notificationBlock'] = (ex['notificationApps'] as List).isNotEmpty;
    state = AsyncData(cur);
    try {
      final saved = await ref.read(repoProvider).saveBlocklist(cur);
      state = AsyncData(saved);
      await syncNativeWith(await settingsOrNull(ref), saved);
    } catch (e) {
      state = AsyncData(prev);
      rethrow;
    }
  }
}

final blocklistProvider = AsyncNotifierProvider<BlocklistNotifier, Map<String, dynamic>>(BlocklistNotifier.new);

// ---------- Study Shield data ----------
final onboardingProvider = FutureProvider<Map<String, dynamic>>((ref) => ref.read(repoProvider).getOnboarding());
final settingsProvider = FutureProvider<Map<String, dynamic>>((ref) => ref.read(repoProvider).getSettings());
final achievementsProvider = FutureProvider.autoDispose<Map<String, dynamic>>((ref) => ref.read(repoProvider).achievements());
final catalogProvider = FutureProvider<List<Map<String, dynamic>>>((ref) => ref.read(repoProvider).catalog());
/// Set when a study session finishes naturally (drives the Milestone card).
final completedProvider = StateProvider<Map<String, dynamic>?>((ref) => null);

Future<Map<String, dynamic>?> settingsOrNull(Ref ref) async {
  try {
    return await ref.read(settingsProvider.future);
  } catch (_) {
    return null;
  }
}

/// Pushes blocklist + settings to the native blocker (what Accessibility / Notification service read).
Future<void> syncNativeWith(Map<String, dynamic>? s, Map<String, dynamic> bl) async {
  final m = jsonDecode(jsonEncode(bl)) as Map<String, dynamic>;
  if (s != null) {
    if (s['blockApps'] == false) m['apps'] = [];
    final ex = m['extra'] as Map<String, dynamic>;
    final pk = (m['apps'] as List).map((a) => a['packageName']).toList();
    ex['notificationApps'] = s['blockNotifications'] == true ? pk : [];
    m['notificationBlock'] = s['blockNotifications'] == true && pk.isNotEmpty;
    final reels = ex['reels'] as Map;
    reels['youtube'] = reels['youtube'] == true || s['youtubeStudyMode'] == true;
    m['reelsBlock'] = reels.values.any((v) => v == true);
    if (s['internetProtection'] != true) m['websiteBlock'] = false;
  }
  await Blocker.saveConfig(m, blockSplit: s?['blockSplitScreen'] == true, blockFloating: s?['blockFloatingWindow'] == true);
}

/// Timer look chosen by the user: 'digital' or 'flip'. Saved on the phone.
final timerStyleProvider = StateProvider<String>((ref) => ref.read(prefsProvider).getString('timerStyle') ?? 'digital');
void setTimerStyle(WidgetRef ref, String v) {
  ref.read(timerStyleProvider.notifier).state = v;
  ref.read(prefsProvider).setString('timerStyle', v);
}
