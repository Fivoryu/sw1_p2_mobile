import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/app_config.dart';
import '../models/audit_models.dart';
import '../offline/offline_store.dart';

class AuditService {
  AuditService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  Future<List<MobileAuditEntry>> fetchAudit(String accessToken) async {
    try {
      final response = await _client.get(
        Uri.parse('${AppConfig.apiUrl}/audit/?limit=20'),
        headers: {'Authorization': 'Bearer $accessToken'},
      );
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode >= 200 && response.statusCode < 300) {
        await OfflineStore.audit.put('last', body);
        return ((body['items'] as List?) ?? const []).map((item) => MobileAuditEntry.fromJson(item as Map<String, dynamic>)).toList();
      }
      throw AuditException(body['detail'] as String? ?? 'No se pudo cargar auditoría');
    } catch (_) {
      final cached = OfflineStore.audit.get('last');
      if (cached != null) {
        return (((cached['items'] as List?) ?? const [])).map((item) => MobileAuditEntry.fromJson(Map<String, dynamic>.from(item as Map))).toList();
      }
      rethrow;
    }
  }
}

class AuditException implements Exception {
  const AuditException(this.message);
  final String message;
}
