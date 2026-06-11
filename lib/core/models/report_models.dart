class MobileAiReport {
  const MobileAiReport({
    required this.title,
    required this.summary,
    required this.columns,
    required this.rows,
    required this.interpreter,
  });

  final String title;
  final String summary;
  final List<String> columns;
  final List<Map<String, dynamic>> rows;
  final String interpreter;

  factory MobileAiReport.fromJson(Map<String, dynamic> json) {
    return MobileAiReport(
      title: json['title'] as String? ?? 'Reporte IA',
      summary: json['summary'] as String? ?? '',
      columns: ((json['columns'] as List?) ?? const []).map((item) => item.toString()).toList(),
      rows: ((json['rows'] as List?) ?? const []).map((item) => Map<String, dynamic>.from(item as Map)).toList(),
      interpreter: json['interpreter'] as String? ?? 'rules',
    );
  }
}
