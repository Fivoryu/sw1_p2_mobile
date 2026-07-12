import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/app_config.dart';
import '../models/auth_models.dart';

class AuthService {
  AuthService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  Future<LoginResponse> login({required String email, required String password}) async {
    final response = await _client.post(
      Uri.parse('${AppConfig.apiUrl}/auth/login'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'email': email, 'password': password}),
    );

    final body = jsonDecode(response.body) as Map<String, dynamic>;

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return LoginResponse.fromJson(body);
    }

    throw AuthException(body['detail'] as String? ?? 'No se pudo iniciar sesión');
  }

  Future<CurrentUser> fetchCurrentUser(String accessToken) async {
    final response = await _client.get(
      Uri.parse('${AppConfig.apiUrl}/auth/me'),
      headers: {'Authorization': 'Bearer $accessToken'},
    );

    final body = jsonDecode(response.body) as Map<String, dynamic>;

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return CurrentUser.fromJson(body);
    }

    throw AuthException(body['detail'] as String? ?? 'Sesión inválida');
  }

  static bool isClienteSolicitante(CurrentUser user) {
    final role = user.roleName.toLowerCase();
    return role == 'cliente' || role == 'solicitante';
  }

  Future<void> logout(String accessToken) async {
    await _client.post(
      Uri.parse('${AppConfig.apiUrl}/auth/logout'),
      headers: {'Authorization': 'Bearer $accessToken'},
    );
  }
}

class AuthException implements Exception {
  const AuthException(this.message);

  final String message;
}
