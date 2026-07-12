import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:sw1_mobile/core/offline/offline_store.dart';
import 'package:sw1_mobile/core/offline/sync_models.dart';
import 'package:sw1_mobile/core/offline/sync_queue.dart';
import 'package:sw1_mobile/core/offline/sync_worker.dart';

void main() {
  late SyncQueue queue;
  late SyncWorker worker;

  setUp(() async {
    Hive.init(
      '${Directory.systemTemp.path}/sw1_sync_worker_test_${DateTime.now().microsecondsSinceEpoch}',
    );
    await Hive.openBox<Map>(OfflineStore.syncQueueBoxName);
    queue = SyncQueue();
    worker = SyncWorker(queue: queue);
  });

  tearDown(() async {
    await Hive.close();
  });

  group('SyncWorker', () {
    test('registers executor and calls it on runOnce', () async {
      var called = false;
      SyncOperation? receivedOp;

      worker.register('upload_document', (operation) async {
        called = true;
        receivedOp = operation;
      });

      await queue.enqueue('upload_document', {
        'file_path': '/tmp/doc.pdf',
        'instance_id': 'inst-1',
        'name': 'test.pdf',
        'comment': 'test upload',
      });

      await worker.runOnce();

      expect(called, isTrue);
      expect(receivedOp!.type, 'upload_document');
      expect(receivedOp!.payload['file_path'], '/tmp/doc.pdf');
      expect(receivedOp!.payload['instance_id'], 'inst-1');

      // Operation should be marked done
      expect(queue.pendingCount(), 0);
    });

    test('retries on failure and increments retryCount', () async {
      var attempts = 0;

      worker.register('upload_document', (operation) async {
        attempts++;
        throw Exception('Network failure');
      });

      await queue.enqueue('upload_document', {
        'file_path': '/tmp/doc.pdf',
        'instance_id': 'inst-1',
      });

      // First attempt — fails
      await worker.runOnce();
      expect(attempts, 1);
      expect(queue.pendingCount(), 1); // Still pending (failed but retryable)

      // Check retryCount in the pending list
      final pending1 = queue.pending().first;
      expect(pending1.retryCount, 1);

      // Second attempt — still fails
      await worker.runOnce();
      expect(attempts, 2);
    });

    test('preserves retries while offline and syncs when back online', () async {
      var online = false;
      var attempts = 0;
      final connectivityAwareWorker = SyncWorker(
        queue: queue,
        isOnline: () async => online,
      );
      connectivityAwareWorker.register('upload_document', (operation) async {
        attempts++;
      });

      await queue.enqueue('upload_document', {
        'file_path': '/tmp/doc.pdf',
        'instance_id': 'inst-1',
      });

      await connectivityAwareWorker.runOnce();

      expect(attempts, 0);
      expect(queue.pending().single.retryCount, 0);

      online = true;
      await connectivityAwareWorker.runOnce();

      expect(attempts, 1);
      expect(queue.pendingCount(), 0);
    });

    test('skips operations that exceed maxSyncRetries', () async {
      var attempts = 0;

      worker.register('upload_document', (operation) async {
        attempts++;
        throw Exception('Persistent failure');
      });

      final op = await queue.enqueue('upload_document', {
        'file_path': '/tmp/doc.pdf',
        'instance_id': 'inst-1',
      });

      // Manually set retryCount to max (3) via Hive
      await OfflineStore.syncQueue.put(
        op.id,
        op.copyWith(retryCount: 3).toJson(),
      );

      await worker.runOnce();
      // Should have been skipped — no executor call
      expect(attempts, 0);
    });

    test('marks failed when executor is not registered', () async {
      await queue.enqueue('unknown_type', {'key': 'value'});

      await worker.runOnce();

      final pending = queue.pending().first;
      expect(pending.status, SyncOperationStatus.failed);
      expect(pending.errorMessage, contains('No hay ejecutor'));
    });

    test(
      'registers create_procedure executor and syncs successfully',
      () async {
        final syncedPayloads = <Map<String, dynamic>>[];

        worker.register('create_procedure', (operation) async {
          syncedPayloads.add(operation.payload);
        });

        await queue.enqueue('create_procedure', {
          'policy_id': 'pol-42',
          'subject': 'Solicitud de vacaciones',
          'summary': 'Iniciado desde catálogo móvil',
          'cached_policy_version': '2026-07-01T00:00:00.000',
        });

        await worker.runOnce();

        expect(syncedPayloads.length, 1);
        expect(syncedPayloads.first['policy_id'], 'pol-42');
        expect(queue.pendingCount(), 0);
      },
    );

    test(
      'create_procedure executor with outdated policy — marks failed with notification',
      () async {
        final notifications = <String>[];

        worker.register('create_procedure', (operation) async {
          // Simulate outdated policy check: throw with descriptive message.
          notifications.add(
            'La política fue actualizada mientras estabas sin conexión.',
          );
          throw Exception('Política desactualizada');
        });

        await queue.enqueue('create_procedure', {
          'policy_id': 'pol-99',
          'subject': 'Solicitud obsoleta',
          'summary': 'Desde caché',
          'cached_policy_version': '2025-01-01T00:00:00.000',
        });

        await worker.runOnce();

        // Should be marked as failed, not done
        expect(queue.pendingCount(), 1);
        final pending = queue.pending().first;
        expect(pending.status, SyncOperationStatus.failed);
        expect(pending.errorMessage, contains('Política desactualizada'));
        expect(notifications.length, 1);
      },
    );

    test(
      'create_procedure executor: policy not found in catalog — marks failed',
      () async {
        worker.register('create_procedure', (operation) async {
          // Simulate policy removed from catalog
          throw Exception('Política no encontrada en el catálogo');
        });

        await queue.enqueue('create_procedure', {
          'policy_id': 'pol-removed',
          'subject': 'Trámite eliminado',
          'summary': '',
          'cached_policy_version': '2026-06-01T00:00:00.000',
        });

        await worker.runOnce();

        expect(queue.pendingCount(), 1);
        final pending = queue.pending().first;
        expect(pending.errorMessage, contains('Política no encontrada'));
      },
    );
  });

  group('SyncQueue', () {
    test('pendingCount reflects enqueued items', () async {
      // Test uses the Hive box opened in setUp.
      // This test must run after all SyncWorker tests to verify isolation.
      final current = queue.pendingCount();
      await queue.enqueue('upload_document', {'file': 'a.pdf'});
      expect(queue.pendingCount(), current + 1);
      await queue.enqueue('upload_document', {'file': 'b.pdf'});
      expect(queue.pendingCount(), current + 2);
    });
  });
}
