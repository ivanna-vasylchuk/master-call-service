// Мобільний застосунок -> Backend API [JSON/HTTPS]
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

const String apiUrl = String.fromEnvironment('API_URL', defaultValue: 'http://localhost:8000');

class ApiError implements Exception {
  final String message;
  ApiError(this.message);
  @override
  String toString() => message;
}

class Api {
  static String? token;
  static Map<String, dynamic>? me;

  static Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      };

  static dynamic _decode(http.Response r) {
    final body = r.bodyBytes.isEmpty ? null : jsonDecode(utf8.decode(r.bodyBytes));
    if (r.statusCode >= 400) {
      final detail = body is Map && body['detail'] is String ? body['detail'] as String : 'Помилка ${r.statusCode}';
      throw ApiError(detail);
    }
    return body;
  }

  static Future<dynamic> get(String path) async =>
      _decode(await http.get(Uri.parse('$apiUrl$path'), headers: _headers));

  static Future<dynamic> post(String path, [Object? body]) async => _decode(await http.post(
      Uri.parse('$apiUrl$path'), headers: _headers, body: body == null ? null : jsonEncode(body)));

  static Future<dynamic> put(String path, Object body) async =>
      _decode(await http.put(Uri.parse('$apiUrl$path'), headers: _headers, body: jsonEncode(body)));

  /// Завантаження файлу напряму у файлове сховище за тимчасовим посиланням (pre-signed URL).
  static Future<void> uploadToStorage(String url, Uint8List bytes, String contentType) async {
    final r = await http.put(Uri.parse(url), headers: {'Content-Type': contentType}, body: bytes);
    if (r.statusCode >= 300) throw ApiError('Не вдалося завантажити файл (${r.statusCode})');
  }

  static Future<void> login(String email, String password) async {
    final r = await post('/api/auth/login', {'email': email, 'password': password});
    token = r['token'] as String;
    me = Map<String, dynamic>.from(r['user'] as Map);
  }

  static Future<void> register(String email, String password, String name, String phone, String role) async {
    final r = await post('/api/auth/register',
        {'email': email, 'password': password, 'name': name, 'phone': phone, 'role': role});
    token = r['token'] as String;
    me = Map<String, dynamic>.from(r['user'] as Map);
  }

  static Future<void> refreshMe() async {
    me = Map<String, dynamic>.from(await get('/api/auth/me') as Map);
  }

  static void logout() {
    token = null;
    me = null;
  }
}

String contentTypeFor(String name) {
  final n = name.toLowerCase();
  if (n.endsWith('.png')) return 'image/png';
  if (n.endsWith('.webp')) return 'image/webp';
  if (n.endsWith('.heic')) return 'image/heic';
  if (n.endsWith('.pdf')) return 'application/pdf';
  return 'image/jpeg';
}

String fmtDate(dynamic iso) {
  if (iso == null) return '—';
  final d = DateTime.tryParse('$iso${'$iso'.endsWith('Z') ? '' : 'Z'}')?.toLocal();
  if (d == null) return '$iso';
  String two(int v) => v.toString().padLeft(2, '0');
  return '${two(d.day)}.${two(d.month)}.${d.year} ${two(d.hour)}:${two(d.minute)}';
}

String money(dynamic v) => v == null ? '—' : '${(v as num).toStringAsFixed(0)} грн';
