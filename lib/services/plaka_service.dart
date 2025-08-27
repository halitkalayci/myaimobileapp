import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path/path.dart' as path;

class PlakaService {
  static const String baseUrl = 'http://10.0.2.2:8000';
  static const String detectEndpoint = '/plaka/detect-image';
  static const FlutterSecureStorage _storage = FlutterSecureStorage();

  // JWT token'ı al
  static Future<String?> _getToken() async {
    return await _storage.read(key: 'jwt_token');
  }

  // Dosya türü kontrolü
  static bool _isValidImageFile(File file) {
    final extension = path.extension(file.path).toLowerCase();
    final validExtensions = ['.jpg', '.jpeg', '.png', '.bmp', '.gif', '.webp'];
    return validExtensions.contains(extension);
  }

  // Dosya boyutu kontrolü (10MB limit)
  static bool _isValidFileSize(File file) {
    const maxSize = 10 * 1024 * 1024; // 10MB
    return file.lengthSync() <= maxSize;
  }

  // Resim yükle ve plaka tanı
  static Future<Map<String, dynamic>> detectPlaka(File imageFile) async {
    try {
      // Dosya türü kontrolü
      if (!_isValidImageFile(imageFile)) {
        return {
          'success': false,
          'message':
              'Sadece görüntü dosyaları kabul edilir (JPG, PNG, BMP, GIF, WEBP)',
        };
      }

      // Dosya boyutu kontrolü
      if (!_isValidFileSize(imageFile)) {
        return {
          'success': false,
          'message': 'Dosya boyutu 10MB\'dan küçük olmalıdır',
        };
      }

      final token = await _getToken();
      if (token == null) {
        return {
          'success': false,
          'message': 'Token bulunamadı. Lütfen tekrar giriş yapın.',
        };
      }

      // Multipart request oluştur
      var request = http.MultipartRequest(
        'POST',
        Uri.parse('$baseUrl$detectEndpoint'),
      );

      // Authorization header ekle
      request.headers['Authorization'] = 'Bearer $token';

      // Dosyayı ekle - Content-Type manuel olarak belirt
      final extension = path.extension(imageFile.path).toLowerCase();
      MediaType? contentType;

      switch (extension) {
        case '.jpg':
        case '.jpeg':
          contentType = MediaType('image', 'jpeg');
          break;
        case '.png':
          contentType = MediaType('image', 'png');
          break;
        case '.bmp':
          contentType = MediaType('image', 'bmp');
          break;
        case '.gif':
          contentType = MediaType('image', 'gif');
          break;
        case '.webp':
          contentType = MediaType('image', 'webp');
          break;
        default:
          contentType = MediaType('image', 'jpeg');
      }

      request.files.add(
        await http.MultipartFile.fromPath(
          'file',
          imageFile.path,
          contentType: contentType,
        ),
      );

      // Debug: Request detaylarını logla
      print('Request URL: ${request.url}');
      print('Request Headers: ${request.headers}');
      print('Request Files: ${request.files.length}');
      print('File Path: ${imageFile.path}');
      print('File Size: ${imageFile.lengthSync()} bytes');
      print('File Content-Type: $contentType');

      // İsteği gönder
      final streamedResponse = await request.send();
      final response = await http.Response.fromStream(streamedResponse);

      // Debug: Response detaylarını logla
      print('Response Status Code: ${response.statusCode}');
      print('Response Headers: ${response.headers}');
      print('Response Body Length: ${response.body.length}');

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return {
          'success': true,
          'message': 'Plaka başarıyla tanındı',
          'data': data,
        };
      } else {
        // Debug: Hata durumunda response body'yi logla
        print('Error Response Body: ${response.body}');

        Map<String, dynamic> errorData;
        try {
          errorData = jsonDecode(response.body);
          print('Parsed Error Data: $errorData');
        } catch (e) {
          print('JSON Parse Error: $e');
          errorData = {'detail': 'Sunucu hatası: ${response.statusCode}'};
        }

        // Backend'den gelen hata mesajını kontrol et
        String errorMessage = 'Plaka tanıma başarısız';

        if (errorData.containsKey('detail')) {
          errorMessage = errorData['detail'];
        } else if (errorData.containsKey('message')) {
          errorMessage = errorData['message'];
        } else if (errorData.containsKey('error')) {
          errorMessage = errorData['error'];
        }

        print('Final Error Message: $errorMessage');

        return {'success': false, 'message': errorMessage};
      }
    } catch (e) {
      return {'success': false, 'message': 'Bağlantı hatası: $e'};
    }
  }
}
