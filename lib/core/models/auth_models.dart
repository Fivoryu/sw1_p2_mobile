class CurrentUser {
  const CurrentUser({
    required this.id,
    required this.email,
    required this.fullName,
    required this.roleName,
    required this.departmentName,
    required this.isActive,
    this.permissions = const [],
    this.roleId,
    this.departmentId,
  });

  final String id;
  final String email;
  final String fullName;
  final String roleName;
  final String? departmentName;
  final bool isActive;
  final List<String> permissions;
  final String? roleId;
  final String? departmentId;

  factory CurrentUser.fromJson(Map<String, dynamic> json) {
    return CurrentUser(
      id: json['id'] as String,
      email: json['email'] as String,
      fullName: json['full_name'] as String,
      roleName: json['role_name'] as String,
      departmentName: json['department_name'] as String?,
      isActive: json['is_active'] as bool,
      permissions: ((json['permissions'] as List?) ?? const []).map((item) => item.toString()).toList(),
      roleId: json['role_id'] as String?,
      departmentId: json['department_id'] as String?,
    );
  }

  bool hasPermission(String permission) {
    return permissions.contains('*') || permissions.contains(permission);
  }
}

class MobileSession {
  const MobileSession({required this.user, required this.accessToken});

  final CurrentUser user;
  final String accessToken;
}

class LoginResponse {
  const LoginResponse({
    required this.accessToken,
    required this.tokenType,
    required this.user,
  });

  final String accessToken;
  final String tokenType;
  final CurrentUser user;

  factory LoginResponse.fromJson(Map<String, dynamic> json) {
    return LoginResponse(
      accessToken: json['access_token'] as String,
      tokenType: json['token_type'] as String,
      user: CurrentUser.fromJson(json['user'] as Map<String, dynamic>),
    );
  }
}
