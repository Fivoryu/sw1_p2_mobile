import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:sw1_mobile/core/offline/offline_store.dart';
import 'package:sw1_mobile/core/offline/sync_queue.dart';

void main() {
  setUp(() async {
    Hive.init('${Directory.systemTemp.path}/sw1_mobile_test_${DateTime.now().microsecondsSinceEpoch}');
    await Hive.openBox<Map>(OfflineStore.syncQueueBoxName);
  });

  tearDown(() async {
    await Hive.close();
  });

  test('SyncQueue encola y marca operaciones', () async {
    final queue = SyncQueue();
    final op = await queue.enqueue('upload_document', {'file_path': 'demo.txt'});

    expect(queue.pendingCount(), 1);
    expect(queue.pending().first.id, op.id);

    await queue.markDone(op.id);
    expect(queue.pendingCount(), 0);
  });
}
