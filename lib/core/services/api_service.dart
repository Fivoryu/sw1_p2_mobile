import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/app_config.dart';

class ApiService {
  final http.Client _client;
  String? _token;

  ApiService({http.Client? client}) : _client = client ?? http.Client();

  void setToken(String? token) => _token = token;

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        if (_token != null) 'Authorization': 'Bearer $_token',
      };

  Future<http.Response> get(String path) {
    return _client.get(
      Uri.parse('${AppConfig.apiUrl}$path'),
      headers: _headers,
    );
  }

  Future<http.Response> post(String path, Map<String, dynamic> body) {
    return _client.post(
      Uri.parse('${AppConfig.apiUrl}$path'),
      headers: _headers,
      body: jsonEncode(body),
    );
  }
}
