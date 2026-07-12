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

  static const _allowedExtensions = ['.pdf', '.jpg', '.jpeg', '.png'];
  static const _maxFileSizeBytes = 10 * 1024 * 1024; // 10 MB

  final http.Client _client;
  final OfflineFileCache _fileCache;
  final SyncQueue _syncQueue;

  /// Returns null if the file is valid, otherwise an error message.
  static String? validateFile(File file) {
    final ext = file.path.toLowerCase();
    final matched = _allowedExtensions.any((allowed) => ext.endsWith(allowed));
    if (!matched) {
      return 'Formato no permitido. Usá PDF, JPG o PNG.';
    }
    final size = file.lengthSync();
    if (size > _maxFileSizeBytes) {
      return 'El archivo supera los 10 MB.';
    }
    return null;
  }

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

  /// Uploads a document to the backend via multipart request.
  ///
  /// Returns the decoded JSON body from the server on success.
  Future<Map<String, dynamic>> uploadDocument(
    String accessToken,
    String instanceId,
    File file, {
    String? name,
    String? comment,
  }) async {
    final uri = Uri.parse('${AppConfig.apiUrl}/documents/instances/$instanceId/upload');
    final request = http.MultipartRequest('POST', uri)
      ..headers['Authorization'] = 'Bearer $accessToken';

    final fileName = name ?? file.path.split(Platform.pathSeparator).last;
    final mimeType = _mimeFromPath(file.path);

    request.files.add(await http.MultipartFile.fromPath(
      'file',
      file.path,
      filename: fileName,
      contentType: mimeType != null ? http.MediaType.parse(mimeType) : null,
    ));

    if (name != null && name.isNotEmpty) {
      request.fields['name'] = name;
    }
    if (comment != null && comment.isNotEmpty) {
      request.fields['comment'] = comment;
    }

    final streamedResponse = await _client.send(request);
    final response = await http.Response.fromStream(streamedResponse);
    final body = jsonDecode(response.body) as Map<String, dynamic>;

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return body;
    }

    throw DocumentException(body['detail'] as String? ?? 'Error al subir el documento');
  }

  /// Best-effort content-type detection from file extension.
  String? _mimeFromPath(String path) {
    final lower = path.toLowerCase();
    if (lower.endsWith('.pdf')) return 'application/pdf';
    if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) return 'image/jpeg';
    if (lower.endsWith('.png')) return 'image/png';
    return null;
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
