import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class ApiService {
  static const _prefCustomUrl = 'custom_api_base_url';
  static const _prefAuthToken = 'auth_token';
  static const _prefAuthUser = 'auth_user_json';

  static String? _customBaseUrl;
  static String? _token;
  static Map<String, dynamic>? _currentUser;

  static Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final savedUrl = prefs.getString(_prefCustomUrl)?.trim();
    _customBaseUrl =
        (savedUrl != null && savedUrl.isNotEmpty) ? _normalizeUrl(savedUrl) : null;
    _token = prefs.getString(_prefAuthToken);
    final rawUser = prefs.getString(_prefAuthUser);
    if (rawUser != null && rawUser.isNotEmpty) {
      try {
        _currentUser = jsonDecode(rawUser) as Map<String, dynamic>;
      } catch (_) {
        _currentUser = null;
      }
    }
  }

  static String _normalizeUrl(String url) =>
      url.trim().replaceAll(RegExp(r'/+$'), '');

  // Override at build/run time: --dart-define=API_BASE_URL=https://your-api.onrender.com
  static String get defaultBaseUrl {
    const envUrl = String.fromEnvironment('API_BASE_URL');
    if (envUrl.isNotEmpty) return _normalizeUrl(envUrl);
    if (Platform.isAndroid) return 'http://10.0.2.2:8000';
    return 'http://127.0.0.1:8000';
  }

  static String get baseUrl =>
      (_customBaseUrl != null && _customBaseUrl!.isNotEmpty)
          ? _customBaseUrl!
          : defaultBaseUrl;

  static String? get customBaseUrl => _customBaseUrl;
  static Map<String, dynamic>? get currentUser => _currentUser;
  static String? get authToken => _token;
  static bool get isLoggedIn => _currentUser != null;
  static bool get isCloudAccount =>
      _currentUser != null && _currentUser!['source'] != 'offline_guest';

  static Future<void> setCustomBaseUrl(String? url) async {
    final prefs = await SharedPreferences.getInstance();
    final normalized = (url == null || url.trim().isEmpty)
        ? null
        : _normalizeUrl(url);
    _customBaseUrl = normalized;
    if (normalized == null) {
      await prefs.remove(_prefCustomUrl);
    } else {
      await prefs.setString(_prefCustomUrl, normalized);
    }
  }

  static Future<void> _saveSession(
    String token,
    Map<String, dynamic> user,
  ) async {
    _token = token;
    _currentUser = user;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefAuthToken, token);
    await prefs.setString(_prefAuthUser, jsonEncode(user));
  }

  static Future<void> enterOfflineGuest({String fullName = 'Khách Offline'}) async {
    final user = <String, dynamic>{
      'id': 0,
      'full_name': fullName.trim().isEmpty ? 'Khách Offline' : fullName.trim(),
      'contact': 'Chế độ cục bộ',
      'source': 'offline_guest',
    };
    await _saveSession('offline', user);
  }

  static Future<void> logout() async {
    _token = null;
    _currentUser = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefAuthToken);
    await prefs.remove(_prefAuthUser);
  }

  static Future<Map<String, dynamic>> registerUser({
    required String fullName,
    required String contact,
    required String password,
  }) async {
    final response = await http
        .post(
          Uri.parse('$baseUrl/auth/register'),
          headers: {'Content-Type': 'application/json; charset=utf-8'},
          body: jsonEncode({
            'full_name': fullName.trim(),
            'contact': contact.trim(),
            'password': password,
            'source': 'android_app',
          }),
        )
        .timeout(const Duration(seconds: 20));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(_errorMessage(response));
    }
    final data = jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    final user = data['user'] as Map<String, dynamic>;
    final token = data['token']?.toString() ?? '';
    await _saveSession(token, user);
    return data;
  }

  static Future<Map<String, dynamic>> loginUser({
    required String contact,
    required String password,
  }) async {
    final response = await http
        .post(
          Uri.parse('$baseUrl/auth/login'),
          headers: {'Content-Type': 'application/json; charset=utf-8'},
          body: jsonEncode({
            'contact': contact.trim(),
            'password': password,
          }),
        )
        .timeout(const Duration(seconds: 20));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(_errorMessage(response));
    }
    final data = jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    final user = data['user'] as Map<String, dynamic>;
    final token = data['token']?.toString() ?? '';
    await _saveSession(token, user);
    return data;
  }

  static Future<Map<String, dynamic>> submitFeedback({
    required String userName,
    required String contact,
    required int rating,
    required String category,
    required String comment,
  }) async {
    final response = await http
        .post(
          Uri.parse('$baseUrl/feedback'),
          headers: {'Content-Type': 'application/json; charset=utf-8'},
          body: jsonEncode({
            'user_name': userName.trim(),
            'contact': contact.trim(),
            'rating': rating,
            'category': category,
            'comment': comment.trim(),
            'source': 'android_app',
          }),
        )
        .timeout(const Duration(seconds: 20));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(_errorMessage(response));
    }
    return jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
  }

  static Future<Map<String, dynamic>> health() async {
    final response = await http
        .get(Uri.parse('$baseUrl/health'))
        .timeout(const Duration(seconds: 12));
    if (response.statusCode != 200) {
      throw Exception('Backend không phản hồi (${response.statusCode}).');
    }
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  static Future<Map<String, dynamic>> analyzeAudio(
    File file, {
    String engine = 'auto',
  }) async {
    final request = http.MultipartRequest(
      'POST',
      Uri.parse('$baseUrl/analyze/audio?engine=$engine'),
    );
    request.files.add(await http.MultipartFile.fromPath('file', file.path));
    final streamed = await request.send().timeout(const Duration(minutes: 8));
    final response = await http.Response.fromStream(streamed);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(_errorMessage(response));
    }
    return jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
  }

  static Future<Map<String, dynamic>> analyzeVideo(File file) async {
    final request = http.MultipartRequest(
      'POST',
      Uri.parse('$baseUrl/analyze/video'),
    );
    request.files.add(await http.MultipartFile.fromPath('file', file.path));
    final streamed = await request.send().timeout(const Duration(minutes: 8));
    final response = await http.Response.fromStream(streamed);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(_errorMessage(response));
    }
    return jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
  }

  static Future<String> askGemini(String prompt, {String? reportJson}) async {
    final response = await http
        .post(
          Uri.parse('$baseUrl/ai/chat'),
          headers: {'Content-Type': 'application/json; charset=utf-8'},
          body: jsonEncode({'message': prompt, 'analysis_data': reportJson}),
        )
        .timeout(const Duration(minutes: 2));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(_errorMessage(response));
    }
    final data = jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    return data['answer']?.toString() ?? 'Không có nội dung trả về.';
  }

  static String _errorMessage(http.Response r) {
    try {
      final body = jsonDecode(utf8.decode(r.bodyBytes));
      return body['detail']?.toString() ?? 'Lỗi API ${r.statusCode}';
    } catch (_) {
      return 'Lỗi API ${r.statusCode}: ${r.body}';
    }
  }
}
