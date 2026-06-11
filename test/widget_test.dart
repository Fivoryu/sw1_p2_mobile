import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sw1_mobile/app.dart';

void main() {
  testWidgets('Muestra login inicial SW1', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(const Sw1App());
    await tester.pumpAndSettle();

    expect(find.text('SW1 Mobile'), findsOneWidget);
    expect(find.text('Ingresar'), findsOneWidget);
    expect(find.textContaining('Inicio de sesión móvil'), findsOneWidget);
  });
}
