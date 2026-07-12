import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/app_config.dart';
import '../models/policy_models.dart';
import '../models/workflow_models.dart';

class WorkflowService {
  WorkflowService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  Map<String, String> _headers(String accessToken) => {
        'Authorization': 'Bearer $accessToken',
        'Content-Type': 'application/json',
      };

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

  /// Fetches the published policy catalog.
  ///
  /// Returns a list of [PolicySummary]. Throws [WorkflowException] on non-2xx.
  Future<List<PolicySummary>> fetchCatalog(String accessToken) async {
    final response = await _client.get(
      Uri.parse('${AppConfig.apiUrl}/workflow/catalog'),
      headers: {'Authorization': 'Bearer $accessToken'},
    );
    final body = jsonDecode(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return (body as List)
          .map((item) => PolicySummary.fromJson(item as Map<String, dynamic>))
          .toList();
    }
    throw WorkflowException(
        (body as Map<String, dynamic>)['detail'] as String? ?? 'No se pudo cargar el catálogo');
  }

  /// Starts a workflow instance from a published policy.
  ///
  /// Calls `POST /api/v1/workflow/instances` and returns the start result.
  Future<WorkflowStartResult> startWorkflow(
    String accessToken, {
    required String policyId,
    String subject = '',
    String summary = '',
    String? requesterName,
    String? requesterEmail,
  }) async {
    final body = <String, dynamic>{
      'policy_id': policyId,
      'subject': subject,
      'summary': summary,
    };
    if (requesterName != null) {
      body['requester_name'] = requesterName;
    }
    if (requesterEmail != null) {
      body['requester_email'] = requesterEmail;
    }
    final response = await _client.post(
      Uri.parse('${AppConfig.apiUrl}/workflow/instances'),
      headers: _headers(accessToken),
      body: jsonEncode(body),
    );
    final decoded = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return WorkflowStartResult.fromJson(decoded);
    }
    throw WorkflowException(
        decoded['detail'] as String? ?? 'No se pudo iniciar el trámite');
  }
}

class WorkflowException implements Exception {
  const WorkflowException(this.message);

  final String message;
}
