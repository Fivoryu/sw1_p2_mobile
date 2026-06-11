import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/auth_models.dart';

class SessionStorage {
  static const _tokenKey = 'sw1_access_token';
  static const _userKey = 'sw1_current_user';

  Future<void> save(MobileSession session) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tokenKey, session.accessToken);
    await prefs.setString(
      _userKey,
      jsonEncode({
        'id': session.user.id,
        'email': session.user.email,
        'full_name': session.user.fullName,
        'role_name': session.user.roleName,
        'role_id': session.user.roleId,
        'department_id': session.user.departmentId,
        'department_name': session.user.departmentName,
        'is_active': session.user.isActive,
        'permissions': session.user.permissions,
      }),
    );
  }

  Future<MobileSession?> load() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString(_tokenKey);
    final userJson = prefs.getString(_userKey);
    if (token == null || userJson == null) {
      return null;
    }

    try {
      final userMap = jsonDecode(userJson) as Map<String, dynamic>;
      return MobileSession(
        accessToken: token,
        user: CurrentUser.fromJson(userMap),
      );
    } catch (_) {
      await clear();
      return null;
    }
  }

  Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
    await prefs.remove(_userKey);
  }
}
