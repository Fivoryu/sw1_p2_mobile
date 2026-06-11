import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/app_config.dart';
import '../models/ai_client_flow_models.dart';
import '../models/workflow_models.dart';

class AiClientFlowService {
  AiClientFlowService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  Map<String, String> _headers(String accessToken) => {
        'Authorization': 'Bearer $accessToken',
        'Content-Type': 'application/json',
      };

  Future<List<AiPolicySuggestion>> classifyRequest(String accessToken, String text) async {
    final response = await _client.post(
      Uri.parse('${AppConfig.apiUrl}/ai/classify-request'),
      headers: _headers(accessToken),
      body: jsonEncode({'text': text}),
    ).timeout(const Duration(seconds: 20));
    if (response.statusCode >= 200 && response.statusCode < 300) {
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      return ((body['suggestions'] as List? ?? const []))
          .map((item) => AiPolicySuggestion.fromJson(item as Map<String, dynamic>))
          .toList();
    }
    final body = jsonDecode(response.body);
    throw AiClientFlowException((body as Map<String, dynamic>)['detail'] as String? ?? 'No se pudo clasificar la solicitud');
  }

  Future<ClientFlowPreview> previewPolicy(String accessToken, String policyId, String text) async {
    final response = await _client.post(
      Uri.parse('${AppConfig.apiUrl}/ai/client-flow/preview'),
      headers: _headers(accessToken),
      body: jsonEncode({'policy_id': policyId, 'text': text}),
    );
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return ClientFlowPreview.fromJson(body);
    }
    throw AiClientFlowException(body['detail'] as String? ?? 'No se pudo preparar el trámite');
  }

  Future<WorkflowStartResult> startWorkflow(
    String accessToken,
    String policyId,
    String text,
    Map<String, dynamic> prefill,
  ) async {
    final response = await _client.post(
      Uri.parse('${AppConfig.apiUrl}/ai/client-flow/start'),
      headers: _headers(accessToken),
      body: jsonEncode({'policy_id': policyId, 'text': text, 'prefill': prefill}),
    );
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return WorkflowStartResult.fromJson(body);
    }
    throw AiClientFlowException(body['detail'] as String? ?? 'No se pudo iniciar el trámite');
  }
}

class AiClientFlowException implements Exception {
  const AiClientFlowException(this.message);

  final String message;
}
