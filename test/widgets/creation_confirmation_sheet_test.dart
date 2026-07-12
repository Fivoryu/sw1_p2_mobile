import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sw1_mobile/presentation/widgets/creation_confirmation_sheet.dart';

void main() {
  Widget buildSheet({String caseCode = 'TRM-2026-0001', String status = 'en_progreso', String nextStep = 'Completar formulario inicial'}) {
    return MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) {
            return ElevatedButton(
              onPressed: () {
                CreationConfirmationSheet.show(
                  context,
                  caseCode: caseCode,
                  status: status,
                  nextStep: nextStep,
                );
              },
              child: const Text('Show'),
            );
          },
        ),
      ),
    );
  }

  group('CreationConfirmationSheet', () {
    testWidgets('renders código, estado, and próximo_paso', (tester) async {
      await tester.pumpWidget(buildSheet());

      // Tap the button to show the sheet.
      await tester.tap(find.text('Show'));
      await tester.pumpAndSettle();

      // Verify the success header.
      expect(find.text('¡Trámite creado!'), findsOneWidget);

      // Verify detail labels and values.
      expect(find.text('Código'), findsOneWidget);
      expect(find.text('TRM-2026-0001'), findsOneWidget);
      expect(find.text('Estado'), findsOneWidget);
      expect(find.text('en_progreso'), findsOneWidget);
      expect(find.text('Próximo paso'), findsOneWidget);
      expect(find.text('Completar formulario inicial'), findsOneWidget);

      // Verify action button.
      expect(find.text('Ver mis trámites'), findsOneWidget);
    });

    testWidgets('renders custom values', (tester) async {
      await tester.pumpWidget(buildSheet(
        caseCode: 'TRM-2026-0099',
        status: 'pendiente',
        nextStep: 'Esperar revisión del jefe de área',
      ));

      await tester.tap(find.text('Show'));
      await tester.pumpAndSettle();

      expect(find.text('TRM-2026-0099'), findsOneWidget);
      expect(find.text('pendiente'), findsOneWidget);
      expect(find.text('Esperar revisión del jefe de área'), findsOneWidget);
    });

    testWidgets('success check icon is present', (tester) async {
      await tester.pumpWidget(buildSheet());

      await tester.tap(find.text('Show'));
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
    });
  });
}
