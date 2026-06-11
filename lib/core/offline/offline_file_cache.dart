import 'dart:io';

import 'package:path_provider/path_provider.dart';

class OfflineFileCache {
  Future<File> save(String key, List<int> bytes) async {
    final file = await _fileForKey(key);
    await file.parent.create(recursive: true);
    return file.writeAsBytes(bytes, flush: true);
  }

  Future<File?> get(String key) async {
    final file = await _fileForKey(key);
    return file.existsSync() ? file : null;
  }

  Future<File> _fileForKey(String key) async {
    final dir = await getApplicationDocumentsDirectory();
    final safeKey = key.replaceAll(RegExp(r'[^a-zA-Z0-9_.-]'), '_');
    return File('${dir.path}/sw1_cache/$safeKey');
  }
}
