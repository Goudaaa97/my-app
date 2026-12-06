import 'dart:convert';
import 'package:http/http.dart' as http;

const String SB_URL = 'https://xrbjqquywhyqeqfcouem.supabase.co';
const String SB_KEY = 'sb_publishable_6RU90caf1AfcrAExelRTJA_8hyWpJ2i';

class ApiError implements Exception {
  final int status;
  final String body;
  ApiError(this.status, this.body);
  Map<String, dynamic>? get json {
    try {
      final j = jsonDecode(body);
      return j is Map<String, dynamic> ? j : null;
    } catch (_) {
      return null;
    }
  }

  @override
  String toString() => 'HTTP $status';
}

class Api {
  static String? access;
  static String? refresh;
  static String? uid;
  static void Function()? onTokens;

  static Future<String> _call(String method, String path, {Object? body, Map<String, String> headers = const {}, bool auth = true}) async {
    final uri = Uri.parse(SB_URL + path);
    final req = http.Request(method, uri);
    req.headers['apikey'] = SB_KEY;
    req.headers['Authorization'] = 'Bearer ' + (auth ? (access ?? SB_KEY) : SB_KEY);
    req.headers['Content-Type'] = 'application/json';
    req.headers.addAll(headers);
    if (body != null) req.body = body is String ? body : jsonEncode(body);
    final streamed = await req.send().timeout(const Duration(seconds: 45));
    final text = await streamed.stream.bytesToString();
    if (streamed.statusCode < 200 || streamed.statusCode > 299) throw ApiError(streamed.statusCode, text);
    return text;
  }

  static Future<String> _withRefresh(Future<String> Function() f) async {
    try {
      return await f();
    } on ApiError catch (e) {
      if ((e.status == 401 || e.json?['code'] == 'PGRST301') && refresh != null) {
        if (await refreshTokens()) return await f();
      }
      rethrow;
    }
  }

  static void _takeSession(String text) {
    final j = jsonDecode(text) as Map<String, dynamic>;
    access = j['access_token'] as String?;
    refresh = j['refresh_token'] as String?;
    final u = j['user'];
    if (u is Map && u['id'] != null) uid = u['id'] as String;
    onTokens?.call();
  }

  static Future<bool> refreshTokens() async {
    final r = refresh;
    if (r == null) return false;
    try {
      final t = await _call('POST', '/auth/v1/token?grant_type=refresh_token', body: {'refresh_token': r}, auth: false);
      _takeSession(t);
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<void> signIn(String email, String pass) async {
    final t = await _call('POST', '/auth/v1/token?grant_type=password', body: {'email': email, 'password': pass}, auth: false);
    _takeSession(t);
  }

  /// returns true when the account is signed in right away (no email confirmation)
  static Future<bool> signUp(String email, String pass, String name, String phone, String birth) async {
    final data = <String, dynamic>{'full_name': name, 'phone': phone};
    if (birth.trim().isNotEmpty) data['birth_date'] = birth;
    final t = await _call('POST', '/auth/v1/signup', body: {'email': email, 'password': pass, 'data': data}, auth: false);
    final j = jsonDecode(t) as Map<String, dynamic>;
    if (j.containsKey('access_token')) {
      _takeSession(t);
      return true;
    }
    return false;
  }

  static Future<void> recover(String email) async {
    await _call('POST', '/auth/v1/recover', body: {'email': email}, auth: false);
  }

  static Future<Map<String, dynamic>> user() async {
    final t = await _withRefresh(() => _call('GET', '/auth/v1/user'));
    return jsonDecode(t) as Map<String, dynamic>;
  }

  static Future<List<dynamic>> get(String table, String query) async {
    final t = await _withRefresh(() => _call('GET', '/rest/v1/$table?$query'));
    final j = jsonDecode(t);
    return j is List ? j : [];
  }

  static Future<void> upsert(String table, Map<String, dynamic> row, String conflict) async {
    await _withRefresh(() => _call('POST', '/rest/v1/$table?on_conflict=$conflict',
        body: row, headers: {'Prefer': 'resolution=merge-duplicates,return=minimal'}));
  }

  static Future<void> insert(String table, Map<String, dynamic> row) async {
    await _withRefresh(() => _call('POST', '/rest/v1/$table', body: row, headers: {'Prefer': 'return=minimal'}));
  }

  static Future<void> delete(String table, String query) async {
    await _withRefresh(() => _call('DELETE', '/rest/v1/$table?$query'));
  }

  static Future<Map<String, dynamic>> fn(String name, Map<String, dynamic> body) async {
    final t = await _withRefresh(() => _call('POST', '/functions/v1/$name', body: body));
    final j = jsonDecode(t);
    return j is Map<String, dynamic> ? j : {};
  }
}
