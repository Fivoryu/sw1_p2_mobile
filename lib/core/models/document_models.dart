class MobileDocument {
  const MobileDocument({
    required this.id,
    required this.name,
    required this.fileName,
    required this.mimeType,
    required this.version,
    required this.sizeBytes,
    required this.uploadedByName,
  });

  final String id;
  final String name;
  final String fileName;
  final String mimeType;
  final int version;
  final int sizeBytes;
  final String uploadedByName;

  factory MobileDocument.fromJson(Map<String, dynamic> json) {
    final latest = json['latest_version'] as Map<String, dynamic>? ?? const {};
    return MobileDocument(
      id: json['id'] as String,
      name: json['name'] as String? ?? 'Documento',
      fileName: latest['file_name'] as String? ?? json['name'] as String? ?? 'documento',
      mimeType: latest['mime_type'] as String? ?? 'application/octet-stream',
      version: (json['current_version'] as num?)?.toInt() ?? 1,
      sizeBytes: (latest['size_bytes'] as num?)?.toInt() ?? 0,
      uploadedByName: latest['uploaded_by_name'] as String? ?? json['created_by_name'] as String? ?? 'Sistema',
    );
  }
}

class MobileDocumentVersion {
  const MobileDocumentVersion({
    required this.id,
    required this.version,
    required this.fileName,
    required this.mimeType,
    required this.createdAt,
  });

  final String id;
  final int version;
  final String fileName;
  final String mimeType;
  final DateTime createdAt;

  factory MobileDocumentVersion.fromJson(Map<String, dynamic> json) {
    return MobileDocumentVersion(
      id: json['id'] as String,
      version: (json['version_number'] as num?)?.toInt() ?? 1,
      fileName: json['file_name'] as String? ?? 'documento',
      mimeType: json['mime_type'] as String? ?? 'application/octet-stream',
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }
}
