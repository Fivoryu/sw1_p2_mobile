class WorkflowCaseSummary {
  const WorkflowCaseSummary({
    required this.id,
    required this.caseCode,
    required this.policyName,
    required this.currentTaskName,
    required this.currentDepartmentName,
    required this.status,
    required this.progress,
    required this.summary,
    required this.riskLevel,
    required this.anomalyFlags,
    required this.startedAt,
    required this.updatedAt,
  });

  final String id;
  final String caseCode;
  final String policyName;
  final String? currentTaskName;
  final String? currentDepartmentName;
  final String status;
  final int progress;
  final String summary;
  final String riskLevel;
  final List<String> anomalyFlags;
  final DateTime startedAt;
  final DateTime updatedAt;

  factory WorkflowCaseSummary.fromJson(Map<String, dynamic> json) {
    return WorkflowCaseSummary(
      id: json['id'] as String,
      caseCode: json['case_code'] as String,
      policyName: json['policy_name'] as String,
      currentTaskName: json['current_task_name'] as String?,
      currentDepartmentName: json['current_department_name'] as String?,
      status: json['status'] as String,
      progress: (json['progress'] as num?)?.toInt() ?? 0,
      summary: (json['summary'] as String?) ?? '',
      riskLevel: (json['risk_level'] as String?) ?? 'bajo',
      anomalyFlags: ((json['anomaly_flags'] as List?) ?? const []).map((item) => item.toString()).toList(),
      startedAt: DateTime.parse(json['started_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
    );
  }
}

class WorkflowTaskSummary {
  const WorkflowTaskSummary({
    required this.id,
    required this.taskName,
    required this.departmentName,
    required this.status,
    required this.createdAt,
    this.nextAction = '',
  });

  final String id;
  final String taskName;
  final String? departmentName;
  final String status;
  final DateTime createdAt;
  final String nextAction;

  factory WorkflowTaskSummary.fromJson(Map<String, dynamic> json) {
    return WorkflowTaskSummary(
      id: json['id'] as String,
      taskName: json['task_name'] as String,
      departmentName: json['department_name'] as String?,
      status: json['status'] as String,
      createdAt: DateTime.parse(json['created_at'] as String),
      nextAction: (json['next_action'] as String?) ?? '',
    );
  }
}

class WorkflowCaseDetail {
  const WorkflowCaseDetail({
    required this.instance,
    required this.tasks,
  });

  final WorkflowCaseSummary instance;
  final List<WorkflowTaskSummary> tasks;

  factory WorkflowCaseDetail.fromJson(Map<String, dynamic> json) {
    return WorkflowCaseDetail(
      instance: WorkflowCaseSummary.fromJson(json['instance'] as Map<String, dynamic>),
      tasks: ((json['tasks'] as List?) ?? const []).map((item) => WorkflowTaskSummary.fromJson(item as Map<String, dynamic>)).toList(),
    );
  }
}

class WorkflowStartResult {
  const WorkflowStartResult({required this.instance, required this.firstTask});

  final WorkflowCaseSummary instance;
  final WorkflowTaskSummary firstTask;

  factory WorkflowStartResult.fromJson(Map<String, dynamic> json) {
    return WorkflowStartResult(
      instance: WorkflowCaseSummary.fromJson(json['instance'] as Map<String, dynamic>),
      firstTask: WorkflowTaskSummary.fromJson(json['first_task'] as Map<String, dynamic>),
    );
  }
}
