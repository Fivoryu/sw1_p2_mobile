import '../config/app_config.dart';
import 'sync_models.dart';
import 'sync_queue.dart';

typedef SyncExecutor = Future<void> Function(SyncOperation operation);

class SyncWorker {
  SyncWorker({
    required SyncQueue queue,
    Map<String, SyncExecutor>? executors,
  })  : _queue = queue,
        _executors = executors ?? {};

  final SyncQueue _queue;
  final Map<String, SyncExecutor> _executors;
  bool _running = false;

  void register(String type, SyncExecutor executor) {
    _executors[type] = executor;
  }

  Future<void> runOnce() async {
    if (_running) return;
    _running = true;
    try {
      for (final operation in _queue.pending()) {
        if (operation.retryCount >= AppConfig.maxSyncRetries) {
          continue;
        }
        final executor = _executors[operation.type];
        if (executor == null) {
          await _queue.markFailed(operation.id, 'No hay ejecutor para ${operation.type}');
          continue;
        }
        try {
          await executor(operation);
          await _queue.markDone(operation.id);
        } catch (error) {
          await _queue.markFailed(operation.id, '$error');
        }
      }
    } finally {
      _running = false;
    }
  }
}
