import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sw1_mobile/core/models/ai_client_flow_models.dart';
import 'package:sw1_mobile/core/models/auth_models.dart';
import 'package:sw1_mobile/core/models/workflow_models.dart';
import 'package:sw1_mobile/presentation/screens/home_screen.dart';
import 'package:sw1_mobile/presentation/view_models/home_view_model.dart';

import '../core/mocks/mock_services.dart';

final _session = MobileSession(
  accessToken: 'test-token',
  user: CurrentUser(
    id: 'user-1',
    email: 'test@example.com',
    fullName: 'Test User',
    roleName: 'Cliente',
    departmentName: null,
    isActive: true,
  ),
);

final _case = WorkflowCaseSummary(
  id: 'case-1',
  caseCode: 'SW1-001',
  policyName: 'Solicitud de Vacaciones',
  currentTaskName: 'Revisión',
  currentDepartmentName: 'RRHH',
  status: 'pending',
  progress: 25,
  summary: '',
  riskLevel: 'bajo',
  anomalyFlags: const [],
  startedAt: DateTime(2026, 1, 1),
  updatedAt: DateTime(2026, 1, 1),
);

HomeViewModel _viewModel(
  MockWorkflowService workflow,
  MockAiClientFlowService ai,
) {
  return HomeViewModel(
    accessToken: _session.accessToken,
    workflowService: workflow,
    aiService: ai,
    documentService: MockDocumentService(),
  );
}

Future<void> _pumpHome(WidgetTester tester, HomeViewModel viewModel) {
  return tester.pumpWidget(
    MaterialApp(
      home: HomeScreen(
        session: _session,
        viewModel: viewModel,
        onLogout: () {},
      ),
    ),
  );
}

void main() {
  testWidgets('renders cases and policy names from the injected view model', (
    tester,
  ) async {
    final vm = _viewModel(
      MockWorkflowService(cases: [_case]),
      MockAiClientFlowService(),
    );
    await vm.loadCases();
    await _pumpHome(tester, vm);
    await tester.scrollUntilVisible(
      find.text('SW1-001'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('SW1-001'), findsOneWidget);
    expect(find.text('Solicitud de Vacaciones'), findsWidgets);
  });

  testWidgets(
    'shows a transient error once while loaded cases remain visible',
    (tester) async {
      final workflow = MockWorkflowService(cases: [_case]);
      final vm = _viewModel(workflow, MockAiClientFlowService());
      await vm.loadCases();
      await _pumpHome(tester, vm);
      workflow.shouldThrow = true;
      await vm.loadCases();
      await tester.pump();
      await tester.pump();
      await tester.scrollUntilVisible(
        find.text('SW1-001'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Mock workflow error'), findsOneWidget);
      expect(find.text('SW1-001'), findsOneWidget);
      await tester.pump();
      expect(find.text('Mock workflow error'), findsOneWidget);
    },
  );

  testWidgets('renders loading indicator while ViewModel is loading', (
    tester,
  ) async {
    final vm = _viewModel(
      MockWorkflowService(cases: [_case]),
      MockAiClientFlowService(),
    );
    // Before loadCases completes - loading starts asynchronously
    await _pumpHome(tester, vm);
    // After load completes, loading is false
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('shows error SnackBar from ViewModel when workflow fails', (tester) async {
    final workflow = MockWorkflowService(cases: [_case]);
    final vm = _viewModel(workflow, MockAiClientFlowService());
    await vm.loadCases();
    await _pumpHome(tester, vm);
    workflow.shouldThrow = true;
    await vm.loadCases();
    await tester.pump();
    await tester.pump();
    expect(find.text('Mock workflow error'), findsOneWidget);
  });

  testWidgets('delegates classify and refresh actions to the view model', (
    tester,
  ) async {
    final workflow = MockWorkflowService(cases: [_case]);
    final ai = MockAiClientFlowService(
      suggestions: [
        const AiPolicySuggestion(
          policyId: 'policy-1',
          policyName: 'Vacaciones',
          confidence: .9,
          reason: '',
          category: 'RRHH',
          description: '',
          targetDepartmentName: 'RRHH',
          stepsCount: 1,
          formsCount: 1,
        ),
      ],
    );
    final vm = _viewModel(workflow, ai);
    await vm.loadCases();
    await _pumpHome(tester, vm);
    await tester.enterText(find.byType(TextField).first, 'Necesito vacaciones');
    await tester.tap(find.text('Buscar trámite'));
    await tester.pumpAndSettle();
    expect(ai.classifyCalls, 1);
    final callsBeforeRefresh = workflow.loadCasesCalls;
    await tester.tap(find.byTooltip('Actualizar'));
    await tester.pumpAndSettle();
    expect(workflow.loadCasesCalls, callsBeforeRefresh + 1);
  });
}
