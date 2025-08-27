import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class AuthService {
  static const String baseUrl = 'http://10.0.2.2:8000';
  static const String loginEndpoint = '/auth/login';
  static const FlutterSecureStorage _storage = FlutterSecureStorage();

  // JWT token'ı güvenli şekilde sakla
  static Future<void> saveToken(String token) async {
    await _storage.write(key: 'jwt_token', value: token);
  }

  // JWT token'ı al
  static Future<String?> getToken() async {
    return await _storage.read(key: 'jwt_token');
  }

  // JWT token'ı sil (çıkış yaparken)
  static Future<void> deleteToken() async {
    await _storage.delete(key: 'jwt_token');
  }

  // Giriş yap
  static Future<Map<String, dynamic>> login(
    String email,
    String password,
  ) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl$loginEndpoint'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'email': email, 'password': password}),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final token = data['access_token'];
        if (token != null) {
          await saveToken(token);
          return {'success': true, 'message': 'Giriş başarılı', 'token': token};
        } else {
          return {'success': false, 'message': 'Token alınamadı'};
        }
      } else {
        final errorData = jsonDecode(response.body);
        return {
          'success': false,
          'message': errorData['message'] ?? 'Giriş başarısız',
        };
      }
    } catch (e) {
      return {'success': false, 'message': 'Bağlantı hatası: $e'};
    }
  }

  // Kullanıcının giriş yapmış olup olmadığını kontrol et
  static Future<bool> isLoggedIn() async {
    final token = await getToken();
    return token != null;
  }

  // Çıkış yap
  static Future<void> logout() async {
    await deleteToken();
  }
}
