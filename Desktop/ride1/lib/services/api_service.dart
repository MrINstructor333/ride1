// lib/services/api_service.dart
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';

class ApiService {
  // Use your computer's IP address for mobile device connections
  // Change this to your computer's actual IP address
  static const String baseUrl = 'http://10.181.172.168:8000';

  // Auth endpoints
  static const String registerClient = '/auth/register-client';
  static const String registerDriver = '/auth/register-driver';
  static const String requestOtpEndpoint = '/auth/request-otp';
  static const String verifyOtpEndpoint = '/auth/verify-otp';

  // Driver endpoints
  static const String driverUpdateLocation = '/driver/update-location';
  static const String driverStats = '/driver/stats';

  // Rider endpoints
  static const String riderHistory = '/rider/history';
  static const String riderRateDriver = '/rider/rate-driver';

  // Payment endpoints
  static const String initiatePayment = '/payment/initiate';

  // Admin endpoints
  static const String adminConfig = '/admin/config';

  Future<Map<String, String>> _getHeaders() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('auth_token') ?? '';
    return {
      'Content-Type': 'application/x-www-form-urlencoded',
      if (token.isNotEmpty) 'Authorization': 'Bearer $token',
    };
  }

  Future<http.Response> post(String endpoint, Map<String, String> body) async {
    final headers = await _getHeaders();
    final response = await http.post(
      Uri.parse('$baseUrl$endpoint'),
      headers: headers,
      body: body,
    );
    return response;
  }

  Future<http.Response> get(String endpoint) async {
    final headers = await _getHeaders();
    final response = await http.get(
      Uri.parse('$baseUrl$endpoint'),
      headers: headers,
    );
    return response;
  }

  // Authentication methods
  Future<Map<String, dynamic>> requestOtp(String phone, String role) async {
    try {
      final response = await post(requestOtpEndpoint, {
        'phone': phone,
        'role': role,
      });

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data.containsKey('bypass') && data['bypass'] == true) {
          // OTP bypass is enabled, directly return token
          final token = data['token'];
          final userRole = data['role'];
          final externalId = data['external_id'];

          // Save token to shared preferences
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString('auth_token', token);
          await prefs.setString('user_role', userRole);
          await prefs.setString('user_phone', phone);
          await prefs.setString('user_external_id', externalId);

          return {
            'success': true,
            'bypass': true,
            'token': token,
            'role': userRole,
          };
        }
        return {'success': true, 'sent': data['sent'] ?? true};
      } else {
        return {'success': false, 'error': 'Failed to request OTP'};
      }
    } catch (e) {
      return {'success': false, 'error': 'Network error: ${e.toString()}'};
    }
  }

  Future<Map<String, dynamic>> verifyOtp(
    String phone,
    String role,
    String code,
  ) async {
    try {
      final response = await post(verifyOtpEndpoint, {
        'phone': phone,
        'role': role,
        'code': code,
      });

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final token = data['token'];
        final userRole = data['role'];
        final externalId = data['external_id'];

        // Save token to shared preferences
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('auth_token', token);
        await prefs.setString('user_role', userRole);
        await prefs.setString('user_phone', phone);
        await prefs.setString('user_external_id', externalId);

        return {
          'success': true,
          'token': token,
          'role': userRole,
          'external_id': externalId,
        };
      } else {
        return {'success': false, 'error': 'Invalid OTP code'};
      }
    } catch (e) {
      return {'success': false, 'error': 'Network error: ${e.toString()}'};
    }
  }

  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('auth_token');
    await prefs.remove('user_role');
    await prefs.remove('user_email');
    await prefs.remove('user_name');
  }

  Future<bool> isLoggedIn() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('auth_token');
    return token != null && token.isNotEmpty;
  }

  Future<String?> getUserRole() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('user_role');
  }
}
