import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/app_config.dart';
import '../models/report_models.dart';
import '../offline/offline_store.dart';

class ReportService {
  ReportService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  Future<MobileAiReport> generateTextReport(String accessToken, String query) async {
    try {
      final response = await _client.post(
        Uri.parse('${AppConfig.apiUrl}/ai/reports/text'),
        headers: {'Authorization': 'Bearer $accessToken', 'Content-Type': 'application/json'},
        body: jsonEncode({'query': query, 'export_format': 'dashboard'}),
      );
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode >= 200 && response.statusCode < 300) {
        await OfflineStore.reports.put('last', body);
        return MobileAiReport.fromJson(body);
      }
      throw ReportException(body['detail'] as String? ?? 'No se pudo generar reporte');
    } catch (_) {
      final cached = OfflineStore.reports.get('last');
      if (cached != null) {
        return MobileAiReport.fromJson(Map<String, dynamic>.from(cached));
      }
      rethrow;
    }
  }
}

class ReportException implements Exception {
  const ReportException(this.message);
  final String message;
}
