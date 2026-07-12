import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sw1_mobile/core/models/workflow_models.dart';
import 'package:sw1_mobile/presentation/widgets/task_stepper.dart';

WorkflowTaskSummary _task({
  required String id,
  required String taskName,
  required String status,
  String departmentName = 'RRHH',
  String nextAction = '',
}) {
  return WorkflowTaskSummary(
    id: id,
    taskName: taskName,
    departmentName: departmentName,
    status: status,
    createdAt: DateTime(2026, 7, 10),
    nextAction: nextAction,
  );
}

Widget _wrap(Widget child) {
  return MaterialApp(
    home: Scaffold(body: SingleChildScrollView(child: child)),
  );
}

void main() {
  group('TaskStepper', () {
    testWidgets('renders completed, current, and pending states', (tester) async {
      await tester.pumpWidget(_wrap(
        TaskStepper(
          tasks: [
            _task(id: '1', taskName: 'Revisión inicial', status: 'completed'),
            _task(id: '2', taskName: 'Aprobación del jefe', status: 'pending'),
            _task(id: '3', taskName: 'Firma digital', status: 'pending'),
          ],
        ),
      ));

      // Task names visible
      expect(find.text('Revisión inicial'), findsOneWidget);
      expect(find.text('Aprobación del jefe'), findsOneWidget);
      expect(find.text('Firma digital'), findsOneWidget);

      // Completed task has check icon
      expect(find.byIcon(Icons.check_rounded), findsOneWidget);
      // Current task has filled radio icon
      expect(find.byIcon(Icons.radio_button_checked_rounded), findsOneWidget);
      // Pending task has empty radio icon
      expect(find.byIcon(Icons.radio_button_unchecked_rounded), findsOneWidget);
    });

    testWidgets('all completed shows all check icons and no current indicator', (tester) async {
      await tester.pumpWidget(_wrap(
        TaskStepper(
          tasks: [
            _task(id: '1', taskName: 'Revisión', status: 'completed'),
            _task(id: '2', taskName: 'Aprobación', status: 'completado'),
            _task(id: '3', taskName: 'Firma', status: 'done'),
          ],
        ),
      ));

      // All three have check icons
      expect(find.byIcon(Icons.check_rounded), findsNWidgets(3));
      // No radio icons
      expect(find.byIcon(Icons.radio_button_checked_rounded), findsNothing);
      expect(find.byIcon(Icons.radio_button_unchecked_rounded), findsNothing);
    });

    testWidgets('all pending shows one current and rest empty', (tester) async {
      await tester.pumpWidget(_wrap(
        TaskStepper(
          tasks: [
            _task(id: '1', taskName: 'Paso 1', status: 'pending'),
            _task(id: '2', taskName: 'Paso 2', status: 'pending'),
          ],
        ),
      ));

      // First pending is "current" (filled radio), second is empty
      expect(find.byIcon(Icons.radio_button_checked_rounded), findsOneWidget);
      expect(find.byIcon(Icons.radio_button_unchecked_rounded), findsOneWidget);
    });

    testWidgets('tasks rendered in correct order', (tester) async {
      await tester.pumpWidget(_wrap(
        TaskStepper(
          tasks: [
            _task(id: '3', taskName: 'Tercera', status: 'completed'),
            _task(id: '1', taskName: 'Primera', status: 'completed'),
            _task(id: '2', taskName: 'Segunda', status: 'pending'),
          ],
        ),
      ));

      // Verify order via position: the widget tree renders in order,
      // so the first occurrence of each text should be in the correct order.
      final tercerPos = tester.getTopLeft(find.text('Tercera')).dy;
      final primerPos = tester.getTopLeft(find.text('Primera')).dy;
      final segundPos = tester.getTopLeft(find.text('Segunda')).dy;

      expect(tercerPos, lessThan(primerPos));
      expect(primerPos, lessThan(segundPos));
    });

    testWidgets('empty tasks list shows placeholder', (tester) async {
      await tester.pumpWidget(_wrap(
        TaskStepper(tasks: const []),
      ));

      expect(find.text('No hay tareas registradas todavía.'), findsOneWidget);
    });

    testWidgets('current task shows nextAction chip when available', (tester) async {
      await tester.pumpWidget(_wrap(
        TaskStepper(
          tasks: [
            _task(id: '1', taskName: 'Revisión', status: 'pending', nextAction: 'Subir DNI escaneado'),
            _task(id: '2', taskName: 'Aprobación', status: 'pending'),
          ],
        ),
      ));

      // Current task (first pending) should show nextAction
      expect(find.text('Subir DNI escaneado'), findsOneWidget);
    });
  });
}
