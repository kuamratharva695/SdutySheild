import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../config/env.dart';

class ApiException implements Exception {
  final String message;
  final int? status;
  final String? code; // e.g. 'SUSPENDED' (sent by the server)
  ApiException(this.message, [this.status, this.code]);
  @override
  String toString() => message;
}

abstract class ApiService {
  Future<dynamic> get(String path, {Map<String, dynamic>? query});
  Future<dynamic> post(String path, [Map<String, dynamic>? body]);
  Future<dynamic> put(String path, [Map<String, dynamic>? body]);
  Future<dynamic> delete(String path);
}

class RealApiService implements ApiService {
  final SharedPreferences prefs;
  late final Dio _dio;

  RealApiService(this.prefs) {
    _dio = Dio(BaseOptions(
      baseUrl: Env.apiBaseUrl,
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 20),
      headers: {'Content-Type': 'application/json'},
    ));
    _dio.interceptors.add(InterceptorsWrapper(onRequest: (o, h) {
      final t = prefs.getString('token');
      if (t != null) o.headers['Authorization'] = 'Bearer $t';
      h.next(o);
    }, onError: (e, h) {
      if (e.response?.statusCode == 401) prefs.remove('token');
      // Admin suspended this user: forget the login and remember it, so the app can show "Your ID is suspended".
      final body = e.response?.data;
      if (e.response?.statusCode == 403 && body is Map && body['code'] == 'SUSPENDED') {
        prefs.remove('token');
        prefs.setBool('suspended', true);
      }
      h.next(e);
    }));
  }

  Future<dynamic> _send(String m, String path, {dynamic data, Map<String, dynamic>? query}) async {
    try {
      final r = await _dio.request(path, data: data, queryParameters: query, options: Options(method: m));
      return r.data;
    } on DioException catch (e) {
      final d = e.response?.data;
      String msg = 'Network error. Check internet / API_BASE_URL.';
      String? code;
      if (d is Map) {
        msg = (d['message'] ?? d['error'] ?? msg).toString();
        code = d['code']?.toString();
      } else if (e.response != null) {
        msg = 'Server error (${e.response!.statusCode})';
      }
      throw ApiException(msg, e.response?.statusCode, code);
    }
  }

  @override
  Future get(String path, {Map<String, dynamic>? query}) => _send('GET', path, query: query);
  @override
  Future post(String path, [Map<String, dynamic>? body]) => _send('POST', path, data: body ?? {});
  @override
  Future put(String path, [Map<String, dynamic>? body]) => _send('PUT', path, data: body ?? {});
  @override
  Future delete(String path) => _send('DELETE', path);
}
