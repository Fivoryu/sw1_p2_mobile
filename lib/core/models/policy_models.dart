class PolicySummary {
  const PolicySummary({
    required this.id,
    required this.name,
    required this.category,
    required this.description,
    this.targetDepartmentName,
    this.stepsCount = 0,
    this.formsCount = 0,
    this.publishedAt,
  });

  final String id;
  final String name;
  final String category;
  final String description;
  final String? targetDepartmentName;
  final int stepsCount;
  final int formsCount;
  final DateTime? publishedAt;

  factory PolicySummary.fromJson(Map<String, dynamic> json) {
    return PolicySummary(
      id: json['id'] as String,
      name: json['name'] as String,
      category: (json['category'] as String?) ?? '',
      description: (json['description'] as String?) ?? '',
      targetDepartmentName: json['target_department_name'] as String?,
      stepsCount: (json['steps_count'] as num?)?.toInt() ?? 0,
      formsCount: (json['forms_count'] as num?)?.toInt() ?? 0,
      publishedAt: json['published_at'] != null ? DateTime.parse(json['published_at'] as String) : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'category': category,
      'description': description,
      'target_department_name': targetDepartmentName,
      'steps_count': stepsCount,
      'forms_count': formsCount,
      'published_at': publishedAt?.toIso8601String(),
    };
  }
}
