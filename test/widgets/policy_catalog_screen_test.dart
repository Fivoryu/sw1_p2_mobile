import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sw1_mobile/core/models/auth_models.dart';
import 'package:sw1_mobile/core/offline/offline_store.dart';
import 'package:sw1_mobile/core/services/workflow_service.dart';
import 'package:sw1_mobile/presentation/screens/policy_catalog_screen.dart';

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = Directory.systemTemp.createTempSync('sw1_catalog_test_');
    Hive.init(tempDir.path);
    await Hive.openBox<Map>(OfflineStore.policiesBoxName);
  });

  tearDown(() async {
    await Hive.close();
    tempDir.deleteSync(recursive: true);
  });

  final testSession = MobileSession(
    user: const CurrentUser(
      id: 'user-1',
      email: 'test@test.com',
      fullName: 'Test User',
      roleName: 'solicitante',
      departmentName: 'Sistemas',
      isActive: true,
    ),
    accessToken: 'test-token',
  );

  Widget buildScreen({
    bool isOnline = true,
    WorkflowService? workflowService,
  }) {
    return MaterialApp(
      home: PolicyCatalogScreen(
        session: testSession,
        isOnline: isOnline,
        workflowService: workflowService,
      ),
    );
  }

  group('PolicyCatalogScreen', () {
    testWidgets('renders policies from network response', (tester) async {
      final mockClient = MockClient((request) {
        if (request.url.path.contains('/workflow/catalog')) {
          return Future.value(http.Response(
            '[{"id":"pol-1","name":"Solicitud de Vacaciones","category":"RRHH","description":"Trámite para solicitar días libres","target_department_name":"Recursos Humanos","steps_count":3,"forms_count":1,"published_at":"2026-07-01T00:00:00.000"}]',
            200,
          ));
        }
        return Future.value(http.Response('{}', 404));
      });
      final service = WorkflowService(client: mockClient);

      // Use runAsync to let real async operations complete.
      await tester.runAsync(() async {
        await tester.pumpWidget(buildScreen(workflowService: service));
        // Let the async _loadCatalog complete.
        await Future<void>.delayed(const Duration(milliseconds: 200));
        await tester.pump();
      });

      expect(find.text('Solicitud de Vacaciones'), findsOneWidget);
      expect(find.text('3 pasos'), findsOneWidget);
    });

    testWidgets('shows error when network fails and no cache', (tester) async {
      final mockClient = MockClient((_) => Future.value(http.Response('Error', 500)));
      final service = WorkflowService(client: mockClient);

      await tester.runAsync(() async {
        await tester.pumpWidget(buildScreen(workflowService: service));
        await Future<void>.delayed(const Duration(milliseconds: 200));
        await tester.pump();
      });

      expect(find.textContaining('No se pudo cargar el catálogo'), findsOneWidget);
      expect(find.text('Reintentar'), findsOneWidget);
    });
  });
}
