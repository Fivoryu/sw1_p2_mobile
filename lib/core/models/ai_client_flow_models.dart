class AiPolicySuggestion {
  const AiPolicySuggestion({
    required this.policyId,
    required this.policyName,
    required this.confidence,
    required this.reason,
    required this.category,
    required this.description,
    required this.targetDepartmentName,
    required this.stepsCount,
    required this.formsCount,
  });

  final String policyId;
  final String policyName;
  final double confidence;
  final String reason;
  final String category;
  final String description;
  final String? targetDepartmentName;
  final int stepsCount;
  final int formsCount;

  factory AiPolicySuggestion.fromJson(Map<String, dynamic> json) {
    return AiPolicySuggestion(
      policyId: json['policy_id'] as String,
      policyName: json['policy_name'] as String,
      confidence: (json['confidence'] as num?)?.toDouble() ?? 0,
      reason: (json['reason'] as String?) ?? '',
      category: (json['category'] as String?) ?? '',
      description: (json['description'] as String?) ?? '',
      targetDepartmentName: json['target_department_name'] as String?,
      stepsCount: (json['steps_count'] as num?)?.toInt() ?? 0,
      formsCount: (json['forms_count'] as num?)?.toInt() ?? 0,
    );
  }
}

class ClientFlowPreview {
  const ClientFlowPreview({
    required this.policyId,
    required this.policyName,
    required this.category,
    required this.description,
    required this.form,
    required this.suggestions,
    required this.confidence,
    required this.originalText,
  });

  final String policyId;
  final String policyName;
  final String category;
  final String description;
  final Map<String, dynamic>? form;
  final Map<String, dynamic> suggestions;
  final Map<String, double> confidence;
  final String originalText;

  List<Map<String, dynamic>> get fields {
    final rawFields = form?['fields'];
    if (rawFields is! List) return const [];
    return rawFields.whereType<Map>().map((item) => Map<String, dynamic>.from(item)).toList();
  }

  factory ClientFlowPreview.fromJson(Map<String, dynamic> json) {
    final rawConfidence = (json['confidence'] as Map?) ?? const {};
    return ClientFlowPreview(
      policyId: json['policy_id'] as String,
      policyName: json['policy_name'] as String,
      category: (json['category'] as String?) ?? '',
      description: (json['description'] as String?) ?? '',
      form: json['form'] is Map ? Map<String, dynamic>.from(json['form'] as Map) : null,
      suggestions: Map<String, dynamic>.from((json['suggestions'] as Map?) ?? const {}),
      confidence: rawConfidence.map((key, value) => MapEntry(key.toString(), (value as num).toDouble())),
      originalText: json['original_text'] as String,
    );
  }
}
