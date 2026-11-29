import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ApiService {
  static const String _baseUrl = 'https://shoeclean-backend.vercel.app/api';
  static const String _tokenKey = 'token';

  static Future<void> saveToken(String token) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tokenKey, token);
  }

  static Future<String?> getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_tokenKey);
  }

  static Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
  }

  static Future<Map<String, String>> _headers() async {
    final token = await getToken();
    return {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
  }

  static dynamic _handleResponse(http.Response response) {
    dynamic body;
    try {
      body = response.body.isNotEmpty ? jsonDecode(response.body) : null;
    } catch (_) {
      throw Exception(
        'The server did not respond correctly (${response.statusCode})',
      );
    }
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return body;
    }
    final message = body is Map ? body['message'] : null;
    throw Exception(message ?? 'Something went wrong');
  }

  static Future<dynamic> get(String endpoint) async {
    final response = await http.get(
      Uri.parse('$_baseUrl$endpoint'),
      headers: await _headers(),
    );
    return _handleResponse(response);
  }

  static Future<dynamic> post(
    String endpoint,
    Map<String, dynamic> data,
  ) async {
    final response = await http.post(
      Uri.parse('$_baseUrl$endpoint'),
      headers: await _headers(),
      body: jsonEncode(data),
    );
    return _handleResponse(response);
  }

  static Future<dynamic> put(String endpoint, Map<String, dynamic> data) async {
    final response = await http.put(
      Uri.parse('$_baseUrl$endpoint'),
      headers: await _headers(),
      body: jsonEncode(data),
    );
    return _handleResponse(response);
  }

  static Future<dynamic> delete(String endpoint) async {
    final response = await http.delete(
      Uri.parse('$_baseUrl$endpoint'),
      headers: await _headers(),
    );
    return _handleResponse(response);
  }

  static Future<dynamic> postForm(
    String endpoint,
    Map<String, String> fields, {
    String? fileField,
    String? filePath,
  }) {
    return _sendForm('POST', endpoint, fields, fileField, filePath);
  }

  static Future<dynamic> putForm(
    String endpoint,
    Map<String, String> fields, {
    String? fileField,
    String? filePath,
  }) {
    return _sendForm('PUT', endpoint, fields, fileField, filePath);
  }

  static Future<dynamic> _sendForm(
    String method,
    String endpoint,
    Map<String, String> fields,
    String? fileField,
    String? filePath,
  ) async {
    final request = http.MultipartRequest(
      method,
      Uri.parse('$_baseUrl$endpoint'),
    );
    final token = await getToken();
    request.headers['Accept'] = 'application/json';
    if (token != null) request.headers['Authorization'] = 'Bearer $token';
    request.fields.addAll(fields);
    if (fileField != null && filePath != null) {
      final ext = filePath.split('.').last.toLowerCase();
      final type = ext == 'png' ? 'png' : (ext == 'webp' ? 'webp' : 'jpeg');
      final fileExt = type == 'jpeg' ? 'jpg' : type;
      request.files.add(
        await http.MultipartFile.fromPath(
          fileField,
          filePath,
          filename: 'foto_${DateTime.now().millisecondsSinceEpoch}.$fileExt',
          contentType: MediaType('image', type),
        ),
      );
    }
    final response = await http.Response.fromStream(await request.send());
    return _handleResponse(response);
  }

  static Future<Map<String, dynamic>?> _payload() async {
    final token = await getToken();
    if (token == null) return null;
    try {
      final payload = token.split('.')[1];
      final json = utf8.decode(base64Url.decode(base64Url.normalize(payload)));
      return Map<String, dynamic>.from(jsonDecode(json));
    } catch (_) {
      return null;
    }
  }

  static Future<String?> getRole() async {
    final payload = await _payload();
    return payload?['role'];
  }

  static Future<int?> getUserId() async {
    final payload = await _payload();
    return payload?['id_user'];
  }
}
