class MobileAuditEntry {
  const MobileAuditEntry({
    required this.id,
    required this.action,
    required this.resource,
    required this.userEmail,
    required this.createdAt,
  });

  final String id;
  final String action;
  final String resource;
  final String userEmail;
  final DateTime createdAt;

  factory MobileAuditEntry.fromJson(Map<String, dynamic> json) {
    return MobileAuditEntry(
      id: json['id'] as String? ?? '',
      action: json['action'] as String? ?? '',
      resource: json['resource'] as String? ?? '',
      userEmail: json['user_email'] as String? ?? '',
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }
}
