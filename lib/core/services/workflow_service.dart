import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/app_config.dart';
import '../models/workflow_models.dart';

class WorkflowService {
  WorkflowService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  Future<List<WorkflowCaseSummary>> fetchMyCases(String accessToken) async {
    final response = await _client.get(
      Uri.parse('${AppConfig.apiUrl}/workflow/instances/my'),
      headers: {'Authorization': 'Bearer $accessToken'},
    );
    final body = jsonDecode(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return (body as List).map((item) => WorkflowCaseSummary.fromJson(item as Map<String, dynamic>)).toList();
    }
    throw WorkflowException((body as Map<String, dynamic>)['detail'] as String? ?? 'No se pudieron cargar los trámites');
  }

  Future<WorkflowCaseDetail> fetchCaseDetail(String accessToken, String caseId) async {
    final response = await _client.get(
      Uri.parse('${AppConfig.apiUrl}/workflow/instances/$caseId'),
      headers: {'Authorization': 'Bearer $accessToken'},
    );
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return WorkflowCaseDetail.fromJson(body);
    }
    throw WorkflowException(body['detail'] as String? ?? 'No se pudo cargar el detalle del trámite');
  }
}

class WorkflowException implements Exception {
  const WorkflowException(this.message);

  final String message;
}
