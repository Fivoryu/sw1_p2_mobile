import 'package:hive_flutter/hive_flutter.dart';

import '../models/policy_models.dart';

class OfflineStore {
  static const casesBoxName = 'sw1_cases';
  static const caseDetailsBoxName = 'sw1_case_details';
  static const documentsBoxName = 'sw1_documents';
  static const reportsBoxName = 'sw1_reports';
  static const auditBoxName = 'sw1_audit';
  static const syncQueueBoxName = 'sw1_sync_queue';
  static const policiesBoxName = 'sw1_policies';

  static Future<void> init() async {
    await Hive.initFlutter();
    await Future.wait([
      Hive.openBox<Map>(casesBoxName),
      Hive.openBox<Map>(caseDetailsBoxName),
      Hive.openBox<Map>(documentsBoxName),
      Hive.openBox<Map>(reportsBoxName),
      Hive.openBox<Map>(auditBoxName),
      Hive.openBox<Map>(syncQueueBoxName),
      Hive.openBox<Map>(policiesBoxName),
    ]);
  }

  static Box<Map> get cases => Hive.box<Map>(casesBoxName);
  static Box<Map> get caseDetails => Hive.box<Map>(caseDetailsBoxName);
  static Box<Map> get documents => Hive.box<Map>(documentsBoxName);
  static Box<Map> get reports => Hive.box<Map>(reportsBoxName);
  static Box<Map> get audit => Hive.box<Map>(auditBoxName);
  static Box<Map> get syncQueue => Hive.box<Map>(syncQueueBoxName);
  static Box<Map> get policies => Hive.box<Map>(policiesBoxName);

  /// Caches a full catalog response. Each item is stored as a raw Map
  /// so it can be deserialized later via [PolicySummary.fromJson].
  static Future<void> savePolicies(List<PolicySummary> policiesList) async {
    await policies.clear();
    for (final policy in policiesList) {
      await policies.put(policy.id, policy.toJson());
    }
  }

  /// Returns cached policies or null if the box is empty.
  static List<PolicySummary>? getCachedPolicies() {
    if (policies.isEmpty) return null;
    return policies.values
        .map((item) => PolicySummary.fromJson(Map<String, dynamic>.from(item)))
        .toList();
  }

  /// Returns the [publishedAt] timestamp for a cached policy, or null if not cached.
  static DateTime? getCachedPolicyVersion(String policyId) {
    final raw = policies.get(policyId);
    if (raw == null) return null;
    final publishedAt = raw['published_at'];
    if (publishedAt == null) return null;
    return DateTime.tryParse(publishedAt.toString());
  }
}
