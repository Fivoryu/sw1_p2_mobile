import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sw1_mobile/presentation/widgets/offline_banner.dart';

void main() {
  group('OfflineBanner', () {
    Widget buildBanner({required bool isOnline, required int pendingCount}) {
      return MaterialApp(
        home: Scaffold(
          body: OfflineBanner(
            isOnline: isOnline,
            pendingCount: pendingCount,
          ),
        ),
      );
    }

    testWidgets('shows nothing when online with no pending', (tester) async {
      await tester.pumpWidget(buildBanner(isOnline: true, pendingCount: 0));

      // OfflineBanner returns SizedBox.shrink() — no visible content
      expect(find.textContaining('Sincronizando'), findsNothing);
      expect(find.textContaining('Sin conexión'), findsNothing);
      expect(find.byIcon(Icons.sync), findsNothing);
      expect(find.byIcon(Icons.wifi_off), findsNothing);
    });

    testWidgets('shows pending sync when online with pending items', (tester) async {
      await tester.pumpWidget(buildBanner(isOnline: true, pendingCount: 3));

      expect(find.textContaining('Sincronizando cambios pendientes'), findsOneWidget);
      expect(find.textContaining('3'), findsOneWidget);
      expect(find.byIcon(Icons.sync), findsOneWidget);
    });

    testWidgets('shows offline message when offline', (tester) async {
      await tester.pumpWidget(buildBanner(isOnline: false, pendingCount: 1));

      expect(find.textContaining('Sin conexión'), findsOneWidget);
      expect(find.textContaining('1'), findsOneWidget);
      expect(find.byIcon(Icons.wifi_off), findsOneWidget);
    });

    testWidgets('shows offline message with zero pending', (tester) async {
      await tester.pumpWidget(buildBanner(isOnline: false, pendingCount: 0));

      expect(find.textContaining('Sin conexión'), findsOneWidget);
      expect(find.textContaining('0'), findsOneWidget);
    });

    testWidgets('uses amber background when offline', (tester) async {
      await tester.pumpWidget(buildBanner(isOnline: false, pendingCount: 1));

      // Find the Material widget inside OfflineBanner — it's the second one
      // (first is from Scaffold)
      final materials = tester.widgetList<Material>(find.byType(Material));
      final bannerMaterial = materials.last;
      expect(bannerMaterial.color, const Color(0xFFFFFBEB));
    });

    testWidgets('uses blue background when online with pending', (tester) async {
      await tester.pumpWidget(buildBanner(isOnline: true, pendingCount: 2));

      final materials = tester.widgetList<Material>(find.byType(Material));
      final bannerMaterial = materials.last;
      expect(bannerMaterial.color, const Color(0xFFEFF6FF));
    });
  });
}
