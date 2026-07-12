import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sw1_mobile/core/models/ai_client_flow_models.dart';
import 'package:sw1_mobile/presentation/widgets/threshold_handler.dart';

AiPolicySuggestion _suggestion({
  String policyId = 'p1',
  String policyName = 'Solicitud de Vacaciones',
  double confidence = 0.92,
  String reason = 'Coincide con tu solicitud de días libres',
}) {
  return AiPolicySuggestion(
    policyId: policyId,
    policyName: policyName,
    confidence: confidence,
    reason: reason,
    category: 'Recursos Humanos',
    description: 'Trámite para solicitar días de vacaciones',
    targetDepartmentName: 'RRHH',
    stepsCount: 3,
    formsCount: 1,
  );
}

Widget _wrap(Widget child) {
  return MaterialApp(
    home: Scaffold(body: SingleChildScrollView(child: child)),
  );
}

void main() {
  group('ThresholdHandler', () {
    // ── > 0.75 band ──────────────────────────────────────────────────
    testWidgets('confidence 0.92 shows "Iniciar directo" button', (tester) async {
      await tester.pumpWidget(_wrap(
        ThresholdHandler(
          confidence: 0.92,
          suggestions: [_suggestion()],
        ),
      ));

      expect(find.text('Iniciar directo'), findsOneWidget);
      expect(find.text('Solicitud de Vacaciones'), findsOneWidget);
      expect(find.textContaining('92%'), findsOneWidget);
      // Should NOT show ranked suggestion cards or catalog message
      expect(find.text('Sugerencias'), findsNothing);
      expect(find.textContaining('No encontramos'), findsNothing);
    });

    testWidgets('confidence 0.92 calls onDirectStart with top suggestion', (tester) async {
      AiPolicySuggestion? received;
      await tester.pumpWidget(_wrap(
        ThresholdHandler(
          confidence: 0.92,
          suggestions: [_suggestion()],
          onDirectStart: (s) => received = s,
        ),
      ));

      await tester.tap(find.text('Iniciar directo'));
      expect(received, isNotNull);
      expect(received!.policyId, 'p1');
    });

    // ── 0.4–0.75 band ────────────────────────────────────────────────
    testWidgets('confidence 0.50 shows ranked suggestions', (tester) async {
      await tester.pumpWidget(_wrap(
        ThresholdHandler(
          confidence: 0.50,
          suggestions: [
            _suggestion(confidence: 0.50, policyName: 'Vacaciones'),
            _suggestion(confidence: 0.42, policyId: 'p2', policyName: 'Permiso Remunerado'),
          ],
        ),
      ));

      expect(find.text('Sugerencias (2)'), findsOneWidget);
      expect(find.text('Vacaciones'), findsOneWidget);
      expect(find.text('Permiso Remunerado'), findsOneWidget);
      expect(find.textContaining('50%'), findsOneWidget);
      expect(find.textContaining('42%'), findsOneWidget);
      // Should NOT show direct start or catalog fallback
      expect(find.text('Iniciar directo'), findsNothing);
      expect(find.textContaining('No encontramos'), findsNothing);
    });

    testWidgets('confidence 0.50 calls onSelectSuggestion when card tapped', (tester) async {
      AiPolicySuggestion? received;
      await tester.pumpWidget(_wrap(
        ThresholdHandler(
          confidence: 0.50,
          suggestions: [_suggestion(confidence: 0.50)],
          onSelectSuggestion: (s) => received = s,
        ),
      ));

      // Tap the suggestion card (the InkWell wrapping the policy name)
      await tester.tap(find.text('Solicitud de Vacaciones'));
      expect(received, isNotNull);
      expect(received!.policyId, 'p1');
    });

    // ── < 0.4 band ───────────────────────────────────────────────────
    testWidgets('confidence 0.30 shows catalog/refine message with exact PRD copy', (tester) async {
      await tester.pumpWidget(_wrap(
        ThresholdHandler(
          confidence: 0.30,
          suggestions: [_suggestion(confidence: 0.30)],
        ),
      ));

      // Exact PRD copy
      expect(
        find.text('No encontramos un trámite que coincida.'),
        findsOneWidget,
      );
      expect(
        find.text('Detalla más tu necesidad o revisa el catálogo completo.'),
        findsOneWidget,
      );
      // Both action buttons present
      expect(find.text('Detallar más'), findsOneWidget);
      expect(find.text('Ver catálogo'), findsOneWidget);
      // Should NOT show direct start or ranked suggestions
      expect(find.text('Iniciar directo'), findsNothing);
      expect(find.text('Sugerencias'), findsNothing);
    });

    testWidgets('confidence 0.30 calls onOpenCatalog when "Ver catálogo" tapped', (tester) async {
      var called = false;
      await tester.pumpWidget(_wrap(
        ThresholdHandler(
          confidence: 0.30,
          suggestions: [_suggestion(confidence: 0.30)],
          onOpenCatalog: () => called = true,
        ),
      ));

      await tester.tap(find.text('Ver catálogo'));
      expect(called, isTrue);
    });

    testWidgets('confidence 0.30 calls onRefineQuery when "Detallar más" tapped', (tester) async {
      var called = false;
      await tester.pumpWidget(_wrap(
        ThresholdHandler(
          confidence: 0.30,
          suggestions: [_suggestion(confidence: 0.30)],
          onRefineQuery: () => called = true,
        ),
      ));

      await tester.tap(find.text('Detallar más'));
      expect(called, isTrue);
    });

    // ── Edge: empty suggestions ──────────────────────────────────────
    testWidgets('empty suggestions shows catalog/refine fallback', (tester) async {
      await tester.pumpWidget(_wrap(
        ThresholdHandler(
          confidence: 0.0,
          suggestions: const [],
        ),
      ));

      expect(find.text('No encontramos un trámite que coincida.'), findsOneWidget);
      expect(find.text('Detalla más tu necesidad o revisa el catálogo completo.'), findsOneWidget);
    });

    // ── Edge: exact boundary 0.75 ────────────────────────────────────
    testWidgets('confidence exactly 0.75 shows ranked suggestions (not direct)', (tester) async {
      await tester.pumpWidget(_wrap(
        ThresholdHandler(
          confidence: 0.75,
          suggestions: [_suggestion(confidence: 0.75)],
        ),
      ));

      // 0.75 is NOT > 0.75, so it falls into the 0.4-0.75 band
      expect(find.text('Sugerencias (1)'), findsOneWidget);
      expect(find.text('Iniciar directo'), findsNothing);
    });

    // ── Edge: exact boundary 0.4 ─────────────────────────────────────
    testWidgets('confidence exactly 0.40 shows ranked suggestions (not catalog)', (tester) async {
      await tester.pumpWidget(_wrap(
        ThresholdHandler(
          confidence: 0.40,
          suggestions: [_suggestion(confidence: 0.40)],
        ),
      ));

      expect(find.text('Sugerencias (1)'), findsOneWidget);
      expect(find.textContaining('No encontramos'), findsNothing);
    });
  });
}
