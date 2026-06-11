import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../config/app_config.dart';
import '../models/document_models.dart';
import '../offline/offline_file_cache.dart';
import '../offline/offline_store.dart';
import '../offline/sync_queue.dart';

class DocumentService {
  DocumentService({http.Client? client, OfflineFileCache? fileCache, SyncQueue? syncQueue})
      : _client = client ?? http.Client(),
        _fileCache = fileCache ?? OfflineFileCache(),
        _syncQueue = syncQueue ?? SyncQueue();

  final http.Client _client;
  final OfflineFileCache _fileCache;
  final SyncQueue _syncQueue;

  Future<List<MobileDocument>> fetchInstanceDocuments(String accessToken, String instanceId) async {
    try {
      final response = await _client.get(
        Uri.parse('${AppConfig.apiUrl}/documents/instances/$instanceId'),
        headers: {'Authorization': 'Bearer $accessToken'},
      );
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode >= 200 && response.statusCode < 300) {
        await OfflineStore.documents.put(instanceId, body);
        return ((body['documents'] as List?) ?? const []).map((item) => MobileDocument.fromJson(item as Map<String, dynamic>)).toList();
      }
      throw DocumentException(body['detail'] as String? ?? 'No se pudieron cargar documentos');
    } catch (_) {
      final cached = OfflineStore.documents.get(instanceId);
      if (cached != null) {
        return (((cached['documents'] as List?) ?? const [])).map((item) => MobileDocument.fromJson(Map<String, dynamic>.from(item as Map))).toList();
      }
      rethrow;
    }
  }

  Future<File> downloadDocument(String accessToken, MobileDocument document) async {
    final cached = await _fileCache.get('${document.id}_v${document.version}_${document.fileName}');
    if (cached != null) {
      return cached;
    }
    final response = await _client.get(
      Uri.parse('${AppConfig.apiUrl}/documents/${document.id}/content'),
      headers: {'Authorization': 'Bearer $accessToken'},
    );
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return _fileCache.save('${document.id}_v${document.version}_${document.fileName}', response.bodyBytes);
    }
    throw const DocumentException('No se pudo descargar el documento');
  }

  Future<void> enqueueUpload(String instanceId, String filePath, String name, String comment) {
    return _syncQueue.enqueue('upload_document', {
      'instance_id': instanceId,
      'file_path': filePath,
      'name': name,
      'comment': comment,
    }).then((_) {});
  }
}

class DocumentException implements Exception {
  const DocumentException(this.message);
  final String message;
}
