import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sw1_mobile/core/services/auth_service.dart';
import 'package:sw1_mobile/presentation/app_shell.dart';

/// Creates an [AuthService] backed by a mock HTTP client that returns
/// a user with the given [roleName] from the `/auth/me` endpoint.
AuthService _mockAuthService(String roleName) {
  final client = MockClient((request) async {
    if (request.url.path.endsWith('/auth/me')) {
      return http.Response(
        jsonEncode({
          'id': 'u1',
          'email': 'user@example.com',
          'full_name': 'Test User',
          'role_name': roleName,
          'department_name': null,
          'is_active': true,
          'permissions': <String>[],
          'role_id': null,
          'department_id': null,
        }),
        200,
      );
    }
    return http.Response('Not found', 404);
  });
  return AuthService(client: client);
}

void main() {
  testWidgets('restore rejects non-Cliente stored session and shows LoginScreen',
      (WidgetTester tester) async {
    // Store an Admin session that will be loaded by SessionStorage on restore.
    SharedPreferences.setMockInitialValues({
      'sw1_access_token': 'fake-admin-token',
      'sw1_current_user': jsonEncode({
        'id': 'u1',
        'email': 'admin@test.com',
        'full_name': 'Admin',
        'role_name': 'Admin',
        'department_name': null,
        'is_active': true,
        'permissions': <String>[],
        'role_id': null,
        'department_id': null,
      }),
    });

    // AuthService returns an Admin user from /auth/me — role gate should reject it.
    final authService = _mockAuthService('Admin');

    await tester.pumpWidget(MaterialApp(
      home: AppShell(authService: authService),
    ));

    // Let restore settle (fetchCurrentUser + role gate check).
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    // Should still show LoginScreen — role was rejected.
    expect(find.text('SW1 Mobile'), findsOneWidget);
    expect(find.text('Ingresar'), findsOneWidget);
    expect(find.textContaining('Inicio de sesión móvil'), findsOneWidget);

    // SnackBar with role-not-supported message should appear.
    expect(find.text('Esta app es solo para solicitantes. Usá la web.'),
        findsOneWidget);

    // Token should have been cleared — verify no session persisted.
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('sw1_access_token'), isNull);
  });

  testWidgets('restore allows Cliente session and shows HomeScreen',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({
      'sw1_access_token': 'fake-cliente-token',
      'sw1_current_user': jsonEncode({
        'id': 'u2',
        'email': 'cliente@test.com',
        'full_name': 'Cliente User',
        'role_name': 'Cliente',
        'department_name': null,
        'is_active': true,
        'permissions': <String>[],
        'role_id': null,
        'department_id': null,
      }),
    });

    final authService = _mockAuthService('Cliente');

    await tester.pumpWidget(MaterialApp(
      home: AppShell(authService: authService),
    ));

    // Let all async work settle: restore + HomeScreen._loadCases.
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));

    // Should NOT be on LoginScreen.
    expect(find.text('Ingresar'), findsNothing);

    // HomeScreen-specific widget: the assistant card header.
    expect(find.text('Asistente inteligente'), findsOneWidget);
  });

  testWidgets('restore allows Solicitante (case-insensitive) and shows HomeScreen',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({
      'sw1_access_token': 'fake-sol-token',
      'sw1_current_user': jsonEncode({
        'id': 'u3',
        'email': 'sol@test.com',
        'full_name': 'Sol User',
        'role_name': 'Solicitante',
        'department_name': null,
        'is_active': true,
        'permissions': <String>[],
        'role_id': null,
        'department_id': null,
      }),
    });

    final authService = _mockAuthService('Solicitante');

    await tester.pumpWidget(MaterialApp(
      home: AppShell(authService: authService),
    ));

    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('Ingresar'), findsNothing);
    expect(find.text('Asistente inteligente'), findsOneWidget);
  });

  testWidgets('restore rejects Auditor stored session and shows LoginScreen',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({
      'sw1_access_token': 'fake-auditor-token',
      'sw1_current_user': jsonEncode({
        'id': 'u4',
        'email': 'auditor@test.com',
        'full_name': 'Auditor',
        'role_name': 'Auditor',
        'department_name': null,
        'is_active': true,
        'permissions': <String>[],
        'role_id': null,
        'department_id': null,
      }),
    });

    final authService = _mockAuthService('Auditor');

    await tester.pumpWidget(MaterialApp(
      home: AppShell(authService: authService),
    ));

    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('Ingresar'), findsOneWidget);
    expect(find.text('Esta app es solo para solicitantes. Usá la web.'),
        findsOneWidget);
    expect(find.text('Asistente inteligente'), findsNothing);
  });
}
