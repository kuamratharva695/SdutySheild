import 'env.dart';

// ======= MOCK <-> REAL BACKEND =======
// Put your server in the .env file:  API_BASE_URL=https://YOUR-APP.onrender.com/api
// With a URL the app talks to the real server (data survives uninstall). Without it, the offline mock is used.
bool get USE_MOCK_API => !Env.hasApiUrl;

const String kAppName = 'Study Shield';
const String kPackageName = 'com.studyshield.app';

/// The only paid plan: Rs.1 for 1 month. No auto-pay, no auto-renew.
const Map<String, dynamic> kProPlan = {'id': 'pro_1month', 'price': 1, 'days': 30};

const List<Map<String, String>> kMusic = [
  {'id': 'rain', 'name': 'Rain', 'asset': 'audio/rain.mp3'},
  {'id': 'ocean', 'name': 'Ocean waves', 'asset': 'audio/ocean.mp3'},
  {'id': 'brown', 'name': 'Deep focus', 'asset': 'audio/brown.mp3'},
  {'id': 'white', 'name': 'White noise', 'asset': 'audio/white.mp3'},
];

/// Paywall reviews. REPLACE with real user reviews before release.
const List<Map<String, String>> kTestimonials = [
  {'name': 'anik78753@gmail.com', 'text': 'This app is such a gem it will not upset you, trust me I upgraded to their pro plan and absolutely love using it. Thank u so much'},
];
