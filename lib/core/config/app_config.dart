// ======= CHANGE THIS ONE FLAG TO SWITCH MOCK <-> REAL BACKEND =======
const bool USE_MOCK_API = false;

const String kAppName = 'Study Lock';
const String kPackageName = 'com.studyshield.app';

/// The only paid plan: Rs.1 for 1 month. No auto-pay, no auto-renew.
const Map<String, dynamic> kProPlan = {'id': 'pro_1month', 'price': 1, 'days': 30};

const List<Map<String, String>> kMusic = [
  {'id': 'rain', 'name': 'Rain', 'asset': 'audio/rain.mp3'},
  {'id': 'forest', 'name': 'Forest', 'asset': 'audio/forest.mp3'},
  {'id': 'lofi', 'name': 'LoFi', 'asset': 'audio/lofi.mp3'},
  {'id': 'white', 'name': 'White Noise', 'asset': 'audio/whitenoise.mp3'},
];

/// Paywall reviews. REPLACE with real user reviews before release.
const List<Map<String, String>> kTestimonials = [
  {'name': 'Sri Chaitanya', 'text': 'This app is such a gem it will not upset you, trust me I upgraded to their pro plan and absolutely love using it. Thank u so much'},
];
