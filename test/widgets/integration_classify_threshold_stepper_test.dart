import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sw1_mobile/core/models/workflow_models.dart';
import 'package:sw1_mobile/presentation/view_models/home_view_model.dart';
import 'package:sw1_mobile/presentation/widgets/task_stepper.dart';
import 'package:sw1_mobile/presentation/widgets/threshold_handler.dart';

import '../core/mocks/mock_services.dart';

Widget _wrap(Widget child) {
  return MaterialApp(
    home: Scaffold(body: SingleChildScrollView(child: child)),
  );
}

/// Simulated flow widget that mimics the classify → threshold → stepper journey.
///
/// Used in integration tests to verify the 3 components work together.
class _ClassifyFlow extends StatefulWidget {
  const _ClassifyFlow({required this.viewModel});

  final HomeViewModel viewModel;

  @override
  State<_ClassifyFlow> createState() => _ClassifyFlowState();
}

class _ClassifyFlowState extends State<_ClassifyFlow> {
  final _controller = TextEditingController(text: 'Necesito vacaciones');
  String _step = 'input'; // input | threshold | stepper

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vm = widget.viewModel;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Step 1: Input + classify button
        TextField(controller: _controller),
        const SizedBox(height: 10),
        ElevatedButton(
          onPressed: () async {
            await vm.classifyRequest(_controller.text);
            if (mounted) {
              setState(() => _step = 'threshold');
            }
          },
          child: const Text('Clasificar'),
        ),
        const SizedBox(height: 20),

        // Step 2: Threshold routing
        if (_step == 'threshold') ...[
          ThresholdHandler(
            confidence: vm.suggestions.isNotEmpty ? vm.suggestions.first.confidence : 0,
            suggestions: vm.suggestions,
            onDirectStart: (_) {
              if (mounted) setState(() => _step = 'stepper');
            },
            onSelectSuggestion: (_) {
              if (mounted) setState(() => _step = 'stepper');
            },
            onOpenCatalog: () {},
            onRefineQuery: () {},
          ),
        ],

        // Step 3: Stepper
        if (_step == 'stepper') ...[
          const SizedBox(height: 16),
          const Text('Tareas del trámite', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          const SizedBox(height: 8),
          TaskStepper(
            tasks: [
              WorkflowTaskSummary(
                id: 't1',
                taskName: 'Revisión de solicitud',
                departmentName: 'RRHH',
                status: 'completed',
                createdAt: DateTime(2026, 7, 10),
              ),
              WorkflowTaskSummary(
                id: 't2',
                taskName: 'Aprobación del jefe',
                departmentName: 'RRHH',
                status: 'pending',
                createdAt: DateTime(2026, 7, 10),
                nextAction: 'Esperando aprobación',
              ),
              WorkflowTaskSummary(
                id: 't3',
                taskName: 'Notificación final',
                departmentName: 'RRHH',
                status: 'pending',
                createdAt: DateTime(2026, 7, 10),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

void main() {
  group('Integration: classify → threshold → stepper', () {
    testWidgets('high confidence (>0.75) routes to direct start → stepper', (tester) async {
      final vm = MockHomeViewModel.withHighConfidence();

      await tester.pumpWidget(_wrap(_ClassifyFlow(viewModel: vm)));

      // Initially: input step
      expect(find.text('Clasificar'), findsOneWidget);

      // Tap classify
      await tester.tap(find.text('Clasificar'));
      await tester.pumpAndSettle();

      // Threshold handler shows "Iniciar directo"
      expect(find.text('Iniciar directo'), findsOneWidget);

      // Tap "Iniciar directo"
      await tester.tap(find.text('Iniciar directo'));
      await tester.pumpAndSettle();

      // Stepper appears
      expect(find.text('Tareas del trámite'), findsOneWidget);
      expect(find.text('Revisión de solicitud'), findsOneWidget);
      expect(find.text('Aprobación del jefe'), findsOneWidget);
      expect(find.text('Notificación final'), findsOneWidget);
    });

    testWidgets('medium confidence (0.50) routes to suggestions → stepper', (tester) async {
      final vm = MockHomeViewModel.withMediumConfidence();

      await tester.pumpWidget(_wrap(_ClassifyFlow(viewModel: vm)));

      // Tap classify
      await tester.tap(find.text('Clasificar'));
      await tester.pumpAndSettle();

      // Threshold handler shows suggestions
      expect(find.text('Sugerencias (2)'), findsOneWidget);

      // Tap the first suggestion (Vacaciones)
      await tester.tap(find.text('Vacaciones'));
      await tester.pumpAndSettle();

      // Stepper appears
      expect(find.text('Tareas del trámite'), findsOneWidget);
      expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    });

    testWidgets('low confidence (<0.4) shows catalog/refine fallback', (tester) async {
      final vm = MockHomeViewModel.withLowConfidence();

      await tester.pumpWidget(_wrap(_ClassifyFlow(viewModel: vm)));

      // Tap classify
      await tester.tap(find.text('Clasificar'));
      await tester.pumpAndSettle();

      // Threshold handler shows catalog/refine
      expect(find.text('No encontramos un trámite que coincida.'), findsOneWidget);
      expect(find.text('Detallar más'), findsOneWidget);
      expect(find.text('Ver catálogo'), findsOneWidget);
      // Stepper should NOT be visible yet
      expect(find.text('Tareas del trámite'), findsNothing);
    });
  });
}
