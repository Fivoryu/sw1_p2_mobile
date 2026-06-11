import 'package:flutter/material.dart';

import '../core/models/auth_models.dart';
import '../core/services/auth_service.dart';
import '../core/services/push_notification_service.dart';
import '../core/services/session_storage.dart';
import 'screens/home_screen.dart';
import 'screens/login_screen.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  final _sessionStorage = SessionStorage();
  final _authService = AuthService();

  MobileSession? _session;
  bool _restoring = true;

  @override
  void initState() {
    super.initState();
    _restoreSession();
  }

  Future<void> _restoreSession() async {
    final stored = await _sessionStorage.load();
    if (stored != null) {
      try {
        final user = await _authService.fetchCurrentUser(stored.accessToken);
        await PushNotificationService.registerDeviceToken(stored.accessToken);
        if (mounted) {
          setState(() {
            _session = MobileSession(user: user, accessToken: stored.accessToken);
          });
        }
      } catch (_) {
        await _sessionStorage.clear();
      }
    }

    if (mounted) {
      setState(() => _restoring = false);
    }
  }

  Future<void> _handleLogin(MobileSession session) async {
    await _sessionStorage.save(session);
    await PushNotificationService.registerDeviceToken(session.accessToken);
    setState(() {
      _session = session;
    });
  }

  Future<void> _handleLogout() async {
    final token = _session?.accessToken;
    if (token != null) {
      try {
        await _authService.logout(token);
      } catch (_) {}
    }
    await _sessionStorage.clear();
    setState(() {
      _session = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_restoring) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (_session == null) {
      return LoginScreen(onLogin: _handleLogin);
    }

    return HomeScreen(session: _session!, onLogout: _handleLogout);
  }
}
