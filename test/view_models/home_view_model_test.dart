import 'dart:io';
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:sw1_mobile/core/connectivity/connectivity_service.dart';
import 'package:sw1_mobile/core/models/ai_client_flow_models.dart';
import 'package:sw1_mobile/core/models/workflow_models.dart';
import 'package:sw1_mobile/presentation/view_models/home_view_model.dart';

import '../core/mocks/mock_services.dart';

WorkflowCaseSummary _case(String id, String code) => WorkflowCaseSummary(
  id: id,
  caseCode: code,
  policyName: 'Vacaciones',
  currentTaskName: 'Revisión',
  currentDepartmentName: 'RRHH',
  status: 'pending',
  progress: 10,
  summary: '',
  riskLevel: 'bajo',
  anomalyFlags: const [],
  startedAt: DateTime(2026, 1, 1),
  updatedAt: DateTime(2026, 1, 1),
);

void main() {
  final suggestion = AiPolicySuggestion(
    policyId: 'policy-1',
    policyName: 'Vacaciones',
    confidence: .9,
    reason: '',
    category: 'RRHH',
    description: '',
    targetDepartmentName: 'RRHH',
    stepsCount: 1,
    formsCount: 1,
  );
  final preview = ClientFlowPreview(
    policyId: 'policy-1',
    policyName: 'Vacaciones',
    category: 'RRHH',
    description: '',
    form: null,
    suggestions: const {},
    confidence: const {},
    originalText: 'Necesito vacaciones',
  );

  test(
    'increments transient error sequence for each workflow failure',
    () async {
      final vm = HomeViewModel(
        accessToken: 'token',
        workflowService: MockWorkflowService(shouldThrow: true),
        aiService: MockAiClientFlowService(),
        documentService: MockDocumentService(),
      );
      await vm.loadCases();
      expect(vm.errorSequence, 1);
      expect(vm.transientError, 'Mock workflow error');
      await vm.loadCases();
      expect(vm.errorSequence, 2);
    },
  );

  test('preview delegates to AI service', () async {
    final ai = MockAiClientFlowService(previewResult: preview);
    final vm = HomeViewModel(
      accessToken: 'token',
      aiService: ai,
      workflowService: MockWorkflowService(),
      documentService: MockDocumentService(),
    );
    expect(await vm.previewPolicy(suggestion, preview.originalText), preview);
    expect(ai.previewCalls, 1);
  });

  test(
    'create starts workflow, selects created case, and reloads cases',
    () async {
      final created = _case('new-case', 'SW1-002');
      final workflow = MockWorkflowService(cases: [created]);
      final ai = MockAiClientFlowService(
        createResult: WorkflowStartResult(
          instance: created,
          firstTask: WorkflowTaskSummary(
            id: 'task-1',
            taskName: 'Inicio',
            departmentName: 'RRHH',
            status: 'pending',
            createdAt: DateTime(2026, 1, 1),
          ),
        ),
      );
      final vm = HomeViewModel(
        accessToken: 'token',
        aiService: ai,
        workflowService: workflow,
        documentService: MockDocumentService(),
      );
      expect(await vm.createCase(preview, const {}), isNotNull);
      expect(ai.createCalls, 1);
      expect(workflow.loadCasesCalls, 1);
      expect(vm.selectedCaseId, created.id);
    },
  );

  test('upload delegates to document service and reloads documents', () async {
    final docService = MockDocumentService();
    final vm = HomeViewModel(
      accessToken: 'token',
      workflowService: MockWorkflowService(cases: [_case('test', 'SW1-099')]),
      aiService: MockAiClientFlowService(),
      documentService: docService,
    );
    final result = await vm.uploadDocument('case-1', File('/tmp/test.pdf'));
    expect(docService.uploadCalls, 1);
    expect(docService.fetchDocsCalls, 1);
    expect(result, isNull);
  });

  test('notifies listeners on loading state change', () async {
    int notifyCount = 0;
    final vm = HomeViewModel(
      accessToken: 'token',
      workflowService: MockWorkflowService(),
      aiService: MockAiClientFlowService(),
      documentService: MockDocumentService(),
    );
    vm.addListener(() => notifyCount++);
    expect(vm.loading, true); // initial loading state
    await vm.loadCases();
    expect(vm.loading, false); // loading completed
    expect(notifyCount, greaterThan(0));
  });

  test('init starts connectivity and loads cases', () async {
    final controller = StreamController<bool>.broadcast();
    final connectivity = ConnectivityServiceForTest(
      online: true,
      stream: controller.stream,
    );
    int notifyCount = 0;
    final vm = HomeViewModel(
      accessToken: 'token',
      workflowService: MockWorkflowService(cases: [_case('test', 'SW1-099')]),
      aiService: MockAiClientFlowService(),
      documentService: MockDocumentService(),
      connectivityService: connectivity,
    );
    vm.addListener(() => notifyCount++);
    await vm.init();
    expect(vm.isOnline, true);
    expect(vm.cases.length, 1);
    await controller.close();
  });

  test('connectivity updates from service stream', () async {
    final controller = StreamController<bool>.broadcast();
    final connectivity = ConnectivityServiceForTest(
      online: true,
      stream: controller.stream,
    );
    final vm = HomeViewModel(
      accessToken: 'token',
      workflowService: MockWorkflowService(),
      aiService: MockAiClientFlowService(),
      documentService: MockDocumentService(),
      connectivityService: connectivity,
    );
    await vm.init();
    expect(vm.isOnline, true);
    controller.add(false);
    await Future.delayed(Duration.zero);
    expect(vm.isOnline, false);
    await controller.close();
  });
}

/// Test-only connectivity service that returns a fixed online state and stream.
class ConnectivityServiceForTest extends ConnectivityService {
  ConnectivityServiceForTest({required this.online, required this.stream});

  final bool online;
  final Stream<bool> stream;

  @override
  Future<bool> isOnline() async => online;

  @override
  Stream<bool> get isOnlineStream => stream;

  @override
  Future<void> dispose() async {}
}
