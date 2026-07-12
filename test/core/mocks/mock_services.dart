import 'dart:io';

import 'package:sw1_mobile/core/models/ai_client_flow_models.dart';
import 'package:sw1_mobile/core/models/document_models.dart';
import 'package:sw1_mobile/core/models/workflow_models.dart';
import 'package:sw1_mobile/core/services/ai_client_flow_service.dart';
import 'package:sw1_mobile/core/services/document_service.dart';
import 'package:sw1_mobile/core/services/workflow_service.dart';
import 'package:sw1_mobile/presentation/view_models/home_view_model.dart';

// ── Mock AiClientFlowService ───────────────────────────────────────────────

class MockAiClientFlowService extends AiClientFlowService {
  MockAiClientFlowService({
    this.suggestions = const [],
    this.shouldThrow = false,
    this.previewResult,
    this.createResult,
  });

  final List<AiPolicySuggestion> suggestions;
  final bool shouldThrow;
  final ClientFlowPreview? previewResult;
  final WorkflowStartResult? createResult;
  int previewCalls = 0;
  int createCalls = 0;
  int classifyCalls = 0;

  @override
  Future<List<AiPolicySuggestion>> classifyRequest(
    String accessToken,
    String text,
  ) async {
    classifyCalls++;
    if (shouldThrow) throw AiClientFlowException('Mock classification error');
    return suggestions;
  }

  @override
  Future<ClientFlowPreview> previewPolicy(
    String accessToken,
    String policyId,
    String text,
  ) async {
    previewCalls++;
    if (shouldThrow || previewResult == null) {
      throw const AiClientFlowException('Mock preview error');
    }
    return previewResult!;
  }

  @override
  Future<WorkflowStartResult> startWorkflow(
    String accessToken,
    String policyId,
    String text,
    Map<String, dynamic> prefill,
  ) async {
    createCalls++;
    if (shouldThrow || createResult == null) {
      throw const AiClientFlowException('Mock creation error');
    }
    return createResult!;
  }
}

// ── Mock WorkflowService ───────────────────────────────────────────────────

class MockWorkflowService extends WorkflowService {
  MockWorkflowService({
    this.cases = const [],
    this.detail,
    this.shouldThrow = false,
  });

  final List<WorkflowCaseSummary> cases;
  final WorkflowCaseDetail? detail;
  bool shouldThrow;
  int loadCasesCalls = 0;

  @override
  Future<List<WorkflowCaseSummary>> fetchMyCases(String accessToken) async {
    loadCasesCalls++;
    if (shouldThrow) throw const WorkflowException('Mock workflow error');
    return cases;
  }

  @override
  Future<WorkflowCaseDetail> fetchCaseDetail(
    String accessToken,
    String caseId,
  ) async {
    if (detail != null) return detail!;
    return WorkflowCaseDetail(
      instance: WorkflowCaseSummary(
        id: caseId,
        caseCode: 'SW1-001',
        policyName: 'Test Policy',
        currentTaskName: 'Review',
        currentDepartmentName: 'RRHH',
        status: 'pending',
        progress: 0,
        summary: '',
        riskLevel: 'bajo',
        anomalyFlags: const [],
        startedAt: DateTime(2026, 7, 10),
        updatedAt: DateTime(2026, 7, 10),
      ),
      tasks: const [],
    );
  }
}

// ── Mock DocumentService ───────────────────────────────────────────────────

class MockDocumentService extends DocumentService {
  MockDocumentService({this.shouldThrowUpload = false});

  final bool shouldThrowUpload;
  int uploadCalls = 0;
  int enqueueCalls = 0;
  int fetchDocsCalls = 0;

  @override
  Future<List<MobileDocument>> fetchInstanceDocuments(
    String accessToken,
    String caseId,
  ) async {
    fetchDocsCalls++;
    return const [];
  }

  @override
  Future<Map<String, dynamic>> uploadDocument(
    String accessToken,
    String instanceId,
    File file, {
    String? name,
    String? comment,
  }) async {
    uploadCalls++;
    if (shouldThrowUpload) throw Exception('Upload failed');
    return {'version': 1, 'hash': 'abc', 'document_id': 'doc-1', 'status': 'active'};
  }

  @override
  Future<void> enqueueUpload(
    String instanceId,
    String filePath,
    String name,
    String comment,
  ) async {
    enqueueCalls++;
  }
}

// ── Mock HomeViewModel factories ────────────────────────────────────────────

class MockHomeViewModel {
  /// Produces a ViewModel where classifyRequest returns high confidence (0.92).
  static HomeViewModel withHighConfidence() {
    final ai = MockAiClientFlowService(
      suggestions: [
        AiPolicySuggestion(
          policyId: 'p1',
          policyName: 'Solicitud de Vacaciones',
          confidence: 0.92,
          reason: 'Coincide con tu solicitud de días libres',
          category: 'Recursos Humanos',
          description: 'Trámite para solicitar vacaciones',
          targetDepartmentName: 'RRHH',
          stepsCount: 3,
          formsCount: 1,
        ),
      ],
    );
    return HomeViewModel(
      accessToken: 'mock-token',
      aiService: ai,
      workflowService: MockWorkflowService(),
      documentService: MockDocumentService(),
    );
  }

  /// Produces a ViewModel where classifyRequest returns medium confidence (0.50).
  static HomeViewModel withMediumConfidence() {
    final ai = MockAiClientFlowService(
      suggestions: [
        AiPolicySuggestion(
          policyId: 'p1',
          policyName: 'Vacaciones',
          confidence: 0.50,
          reason: 'Parcialmente coincide con días libres',
          category: 'Recursos Humanos',
          description: 'Solicitud de vacaciones',
          targetDepartmentName: 'RRHH',
          stepsCount: 3,
          formsCount: 1,
        ),
        AiPolicySuggestion(
          policyId: 'p2',
          policyName: 'Permiso Remunerado',
          confidence: 0.42,
          reason: 'También podría aplicar',
          category: 'Recursos Humanos',
          description: 'Permiso con goce de haber',
          targetDepartmentName: 'RRHH',
          stepsCount: 2,
          formsCount: 1,
        ),
      ],
    );
    return HomeViewModel(
      accessToken: 'mock-token',
      aiService: ai,
      workflowService: MockWorkflowService(),
      documentService: MockDocumentService(),
    );
  }

  /// Produces a ViewModel where classifyRequest returns low confidence (0.30).
  static HomeViewModel withLowConfidence() {
    final ai = MockAiClientFlowService(
      suggestions: [
        AiPolicySuggestion(
          policyId: 'p1',
          policyName: 'Trámite genérico',
          confidence: 0.30,
          reason: 'Baja coincidencia con tu descripción',
          category: 'General',
          description: 'No hay suficiente información',
          targetDepartmentName: null,
          stepsCount: 1,
          formsCount: 1,
        ),
      ],
    );
    return HomeViewModel(
      accessToken: 'mock-token',
      aiService: ai,
      workflowService: MockWorkflowService(),
      documentService: MockDocumentService(),
    );
  }
}
