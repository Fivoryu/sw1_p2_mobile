import 'offline_store.dart';
import 'sync_models.dart';

class SyncQueue {
  Future<SyncOperation> enqueue(String type, Map<String, dynamic> payload) async {
    final now = DateTime.now();
    final operation = SyncOperation(
      id: '${now.microsecondsSinceEpoch}-$type',
      type: type,
      payload: payload,
      createdAt: now,
    );
    await OfflineStore.syncQueue.put(operation.id, operation.toJson());
    return operation;
  }

  List<SyncOperation> pending() {
    return OfflineStore.syncQueue.values
        .map((item) => SyncOperation.fromJson(Map<String, dynamic>.from(item)))
        .where((item) => item.status == SyncOperationStatus.pending || item.status == SyncOperationStatus.failed)
        .toList()
      ..sort((left, right) => left.createdAt.compareTo(right.createdAt));
  }

  int pendingCount() => pending().length;

  Future<void> markDone(String id) async {
    final current = _get(id);
    if (current == null) return;
    await OfflineStore.syncQueue.put(id, current.copyWith(status: SyncOperationStatus.done).toJson());
  }

  Future<void> markFailed(String id, String message) async {
    final current = _get(id);
    if (current == null) return;
    await OfflineStore.syncQueue.put(
      id,
      current
          .copyWith(
            status: SyncOperationStatus.failed,
            retryCount: current.retryCount + 1,
            errorMessage: message,
          )
          .toJson(),
    );
  }

  SyncOperation? _get(String id) {
    final raw = OfflineStore.syncQueue.get(id);
    return raw == null ? null : SyncOperation.fromJson(Map<String, dynamic>.from(raw));
  }
}
