import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Where the backend lives. Override at build time:
///   flutter run --dart-define=API_URL=https://api.example.com
const _defined = String.fromEnvironment('API_URL');

String get apiBase {
  if (_defined.isNotEmpty) return _defined;
  // The Android emulator reaches the host computer at 10.0.2.2.
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) return 'http://10.0.2.2:4000';
  return 'http://localhost:4000';
}

class ApiException implements Exception {
  ApiException(this.message, [this.status = 0]);
  final String message;
  final int status;
  @override
  String toString() => message;
}

class AppUser {
  AppUser(this.id, this.name, this.email);
  final String id;
  final String name;
  final String email;
  factory AppUser.fromJson(Map<String, dynamic> j) => AppUser(j['id'] as String, j['name'] as String? ?? 'Player', j['email'] as String? ?? '');
  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'email': email};
}

/// REST client + saved session. One instance for the whole app.
class Api extends ChangeNotifier {
  Api._();
  static final Api i = Api._();

  String? token;
  AppUser? user;
  bool get signedIn => token != null && user != null;

  Future<void> restore() async {
    final p = await SharedPreferences.getInstance();
    token = p.getString('token');
    final u = p.getString('user');
    if (u != null) user = AppUser.fromJson(jsonDecode(u) as Map<String, dynamic>);
    if (token != null) {
      try {
        user = AppUser.fromJson(await get('/me') as Map<String, dynamic>);
        await _save();
      } on ApiException catch (e) {
        if (e.status == 401) await signOut();
      } catch (_) {
        // Offline: keep the saved session.
      }
    }
    notifyListeners();
  }

  Future<void> _save() async {
    final p = await SharedPreferences.getInstance();
    if (token == null) {
      await p.remove('token');
      await p.remove('user');
    } else {
      await p.setString('token', token!);
      await p.setString('user', jsonEncode(user!.toJson()));
    }
  }

  Future<void> _session(dynamic r) async {
    final m = r as Map<String, dynamic>;
    token = m['token'] as String;
    user = AppUser.fromJson(m['user'] as Map<String, dynamic>);
    await _save();
    notifyListeners();
  }

  Future<void> login(String email, String password) async => _session(await post('/auth/login', {'email': email, 'password': password}));
  Future<void> register(String name, String email, String password) async =>
      _session(await post('/auth/register', {'name': name, 'email': email, 'password': password}));

  Future<void> signOut() async {
    token = null;
    user = null;
    await _save();
    notifyListeners();
  }

  Map<String, String> get _headers => {'content-type': 'application/json', if (token != null) 'authorization': 'Bearer $token'};

  Future<dynamic> get(String path) => _send(() => http.get(Uri.parse('$apiBase$path'), headers: _headers));
  Future<dynamic> post(String path, [Map<String, dynamic>? body]) =>
      _send(() => http.post(Uri.parse('$apiBase$path'), headers: _headers, body: jsonEncode(body ?? {})));

  Future<dynamic> _send(Future<http.Response> Function() f) async {
    http.Response r;
    try {
      r = await f().timeout(const Duration(seconds: 15));
    } catch (_) {
      throw ApiException('Can\'t reach the game server. Check your connection.');
    }
    dynamic data;
    try {
      data = r.body.isEmpty ? null : jsonDecode(r.body);
    } catch (_) {
      data = null;
    }
    if (r.statusCode >= 400) {
      final msg = data is Map && data['error'] is String ? data['error'] as String : 'Something went wrong (${r.statusCode}).';
      if (r.statusCode == 401 && token != null && !r.request!.url.path.startsWith('/auth')) {
        await signOut();
      }
      throw ApiException(msg, r.statusCode);
    }
    return data;
  }

  // ---- matches ----
  Future<List<Map<String, dynamic>>> myMatches() async => ((await get('/matches')) as List).cast<Map<String, dynamic>>();
  Future<Map<String, dynamic>> createMatch(Map<String, dynamic> s) async => (await post('/matches', s)) as Map<String, dynamic>;
  Future<Map<String, dynamic>> join(String code, {String as = 'player', int? team}) async =>
      (await post('/matches/join', {'code': code, 'as': as, 'team': ?team})) as Map<String, dynamic>;
  Future<Map<String, dynamic>> match(String id) async => (await get('/matches/$id')) as Map<String, dynamic>;
  Future<Map<String, dynamic>> watch(String code) async => (await get('/watch/$code')) as Map<String, dynamic>;
  Future<dynamic> action(String id, String name, [Map<String, dynamic>? body]) => post('/matches/$id/$name', body);
}
