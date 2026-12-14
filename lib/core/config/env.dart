import 'package:flutter_dotenv/flutter_dotenv.dart';

class Env {
  static Future<void> load() async {
    try {
      await dotenv.load(fileName: '.env');
    } catch (_) {
      dotenv.testLoad(fileInput: '');
    }
  }

  static String _g(String k, String d) {
    final v = dotenv.env[k];
    return (v == null || v.isEmpty) ? d : v;
  }

  static bool get hasApiUrl => (dotenv.env['API_BASE_URL'] ?? '').trim().isNotEmpty;

  static String get apiBaseUrl => _g('API_BASE_URL', 'http://10.0.2.2:3000/api');

  /// Facebook App ID (developers.facebook.com). Required by Instagram for direct Story sharing.
  static String get facebookAppId => _g('FACEBOOK_APP_ID', '');

  /// OAuth *Web* client ID from Google Cloud (needed so Android returns an idToken).
  static String get googleWebClientId => _g('GOOGLE_WEB_CLIENT_ID', '');
}
