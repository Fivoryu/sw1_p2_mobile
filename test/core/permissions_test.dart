import 'package:flutter_test/flutter_test.dart';
import 'package:sw1_mobile/core/models/auth_models.dart';

void main() {
  test('CurrentUser valida permisos explicitos y wildcard', () {
    const user = CurrentUser(
      id: 'u1',
      email: 'admin@example.com',
      fullName: 'Admin',
      roleName: 'administrador',
      departmentName: null,
      isActive: true,
      permissions: ['documents:read', '*'],
    );

    expect(user.hasPermission('documents:read'), isTrue);
    expect(user.hasPermission('reports:ai'), isTrue);
  });
}
