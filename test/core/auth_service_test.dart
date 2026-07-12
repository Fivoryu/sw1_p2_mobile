import 'package:flutter_test/flutter_test.dart';
import 'package:sw1_mobile/core/models/auth_models.dart';
import 'package:sw1_mobile/core/services/auth_service.dart';

void main() {
  group('AuthService.isClienteSolicitante', () {
    CurrentUser makeUser(String roleName) => CurrentUser(
          id: 'u1',
          email: 'test@example.com',
          fullName: 'Test User',
          roleName: roleName,
          departmentName: null,
          isActive: true,
        );

    test('returns true for "Cliente" (PascalCase)', () {
      final user = makeUser('Cliente');
      expect(AuthService.isClienteSolicitante(user), isTrue);
    });

    test('returns true for "Solicitante" (PascalCase)', () {
      final user = makeUser('Solicitante');
      expect(AuthService.isClienteSolicitante(user), isTrue);
    });

    test('returns false for "Admin"', () {
      final user = makeUser('Admin');
      expect(AuthService.isClienteSolicitante(user), isFalse);
    });

    test('returns false for "Auditor"', () {
      final user = makeUser('Auditor');
      expect(AuthService.isClienteSolicitante(user), isFalse);
    });

    test('returns true for lowercase "cliente"', () {
      final user = makeUser('cliente');
      expect(AuthService.isClienteSolicitante(user), isTrue);
    });

    test('returns true for uppercase "SOLICITANTE"', () {
      final user = makeUser('SOLICITANTE');
      expect(AuthService.isClienteSolicitante(user), isTrue);
    });

    test('returns true for mixed case "cLiEnTe"', () {
      final user = makeUser('cLiEnTe');
      expect(AuthService.isClienteSolicitante(user), isTrue);
    });

    test('returns false for empty string', () {
      final user = makeUser('');
      expect(AuthService.isClienteSolicitante(user), isFalse);
    });
  });
}
