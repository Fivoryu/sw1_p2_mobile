import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import '../core/connectivity/connectivity_service.dart';
import '../core/models/auth_models.dart';
import '../core/offline/sync_queue.dart';
import '../core/offline/sync_worker.dart';
import '../core/services/auth_service.dart';
import '../core/services/ai_client_flow_service.dart';
import '../core/services/document_service.dart';
import '../core/services/push_notification_service.dart';
import '../core/services/session_storage.dart';
import '../core/services/workflow_service.dart';
import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
import 'widgets/offline_banner.dart';
import 'view_models/home_view_model.dart';

class AppShell extends StatefulWidget {
  const AppShell({
    super.key,
    this.authService,
    this.sessionStorage,
    this.connectivityService,
  });

  final AuthService? authService;
  final SessionStorage? sessionStorage;
  final ConnectivityService? connectivityService;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  late final _sessionStorage = widget.sessionStorage ?? SessionStorage();
  late final _authService = widget.authService ?? AuthService();
  late final _connectivityService =
      widget.connectivityService ?? ConnectivityService();
  final _syncQueue = SyncQueue();
  late final _syncWorker = SyncWorker(
    queue: _syncQueue,
    isOnline: _connectivityService.isOnline,
  );
  Timer? _syncTimer;

  /// Stream that emits user-facing messages when a sync operation needs attention.
  final _syncNotificationController = StreamController<String>.broadcast();
  Stream<String> get syncNotifications => _syncNotificationController.stream;

  MobileSession? _session;
  HomeViewModel? _homeViewModel;
  bool _restoring = true;
  int _pendingCount = 0;
  StreamSubscription<String>? _notificationSub;

  @override
  void initState() {
    super.initState();
    try {
      _connectivityService.start();
    } catch (_) {
      // Platform channel may not be available in test environments.
    }
    _notificationSub = syncNotifications.listen((message) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message), duration: const Duration(seconds: 5)),
      );
    });
    _restoreSession();
  }

  @override
  void dispose() {
    _syncTimer?.cancel();
    _homeViewModel?.dispose();
    _connectivityService.dispose();
    _notificationSub?.cancel();
    _syncNotificationController.close();
    super.dispose();
  }

  void _createHomeViewModel(MobileSession session) {
    _homeViewModel?.dispose();
    final viewModel = HomeViewModel(
      accessToken: session.accessToken,
      workflowService: WorkflowService(),
      documentService: DocumentService(syncQueue: _syncQueue),
      aiService: AiClientFlowService(),
      connectivityService: _connectivityService,
      syncQueue: _syncQueue,
    );
    _homeViewModel = viewModel;
    unawaited(viewModel.init());
  }

  void _registerSyncExecutors() {
    final docService = DocumentService(syncQueue: _syncQueue);
    final workflowService = WorkflowService();

    _syncWorker.register('upload_document', (operation) async {
      final token = _session?.accessToken;
      if (token == null) throw Exception('No hay sesión activa');

      final filePath = operation.payload['file_path'] as String;
      final instanceId = operation.payload['instance_id'] as String;
      final name = operation.payload['name'] as String? ?? '';
      final comment = operation.payload['comment'] as String? ?? '';

      await docService.uploadDocument(
        token,
        instanceId,
        File(filePath),
        name: name.isNotEmpty ? name : null,
        comment: comment.isNotEmpty ? comment : null,
      );
    });

    _syncWorker.register('create_procedure', (operation) async {
      final token = _session?.accessToken;
      if (token == null) throw Exception('No hay sesión activa');

      final policyId = operation.payload['policy_id'] as String;
      final subject = operation.payload['subject'] as String? ?? '';
      final summary = operation.payload['summary'] as String? ?? '';
      final cachedVersion =
          operation.payload['cached_policy_version'] as String?;

      // Revalidate: fetch current catalog and check policy version.
      try {
        final catalog = await workflowService.fetchCatalog(token);
        final current = catalog.where((p) => p.id == policyId).firstOrNull;

        if (current == null) {
          _syncNotificationController.add(
            'La política ya no está publicada. Volvé a buscar un trámite disponible.',
          );
          throw Exception('Política no encontrada en el catálogo');
        }

        final currentVersion = current.publishedAt?.toIso8601String();
        if (cachedVersion != null &&
            currentVersion != null &&
            cachedVersion != currentVersion) {
          _syncNotificationController.add(
            'La política fue actualizada mientras estabas sin conexión. Revisá los cambios antes de crear el trámite.',
          );
          throw Exception('Política desactualizada');
        }

        await workflowService.startWorkflow(
          token,
          policyId: policyId,
          subject: subject,
          summary: summary,
        );
      } on WorkflowException {
        rethrow;
      }
    });
  }

  void _startSyncTimer() {
    _syncTimer?.cancel();
    _syncTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      _syncWorker.runOnce();
      if (mounted) {
        setState(() => _pendingCount = _syncQueue.pendingCount());
      }
    });
  }

  Future<void> _restoreSession() async {
    final stored = await _sessionStorage.load();
    if (stored != null) {
      try {
        final user = await _authService.fetchCurrentUser(stored.accessToken);

        if (!AuthService.isClienteSolicitante(user)) {
          await _sessionStorage.clear();
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'Esta app es solo para solicitantes. Usá la web.',
                ),
              ),
            );
          }
        } else {
          // Best-effort: push notification registration failure must not clear session.
          try {
            await PushNotificationService.registerDeviceToken(
              stored.accessToken,
            );
          } catch (_) {}

          if (mounted) {
            final session = MobileSession(
              user: user,
              accessToken: stored.accessToken,
            );
            _createHomeViewModel(session);
            setState(() {
              _session = session;
              _pendingCount = _syncQueue.pendingCount();
            });
            _registerSyncExecutors();
            _startSyncTimer();
          }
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
    if (!AuthService.isClienteSolicitante(session.user)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Esta app es solo para solicitantes. Usá la web.'),
          ),
        );
      }
      return;
    }

    await _sessionStorage.save(session);

    // Best-effort: push notification registration failure must not block login.
    try {
      await PushNotificationService.registerDeviceToken(session.accessToken);
    } catch (_) {}

    _createHomeViewModel(session);
    setState(() {
      _session = session;
      _pendingCount = _syncQueue.pendingCount();
    });
    _registerSyncExecutors();
    _startSyncTimer();
  }

  Future<void> _handleLogout() async {
    _syncTimer?.cancel();
    final token = _session?.accessToken;
    if (token != null) {
      try {
        await _authService.logout(token);
      } catch (_) {}
    }
    await _sessionStorage.clear();
    _homeViewModel?.dispose();
    setState(() {
      _session = null;
      _homeViewModel = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_restoring) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    if (_session == null || _homeViewModel == null) {
      return LoginScreen(onLogin: _handleLogin);
    }

    return StreamBuilder<bool>(
      stream: _connectivityService.isOnlineStream,
      initialData: true,
      builder: (context, snapshot) {
        final isOnline = snapshot.data ?? true;
        return Column(
          children: [
            OfflineBanner(isOnline: isOnline, pendingCount: _pendingCount),
            Expanded(
              child: HomeScreen(
                session: _session!,
                viewModel: _homeViewModel!,
                onLogout: _handleLogout,
                onSyncEnqueued: () {
                  if (mounted) {
                    setState(() => _pendingCount = _syncQueue.pendingCount());
                  }
                },
              ),
            ),
          ],
        );
      },
    );
  }
}
