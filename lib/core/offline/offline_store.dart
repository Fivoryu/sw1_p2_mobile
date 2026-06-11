import 'package:hive_flutter/hive_flutter.dart';

class OfflineStore {
  static const casesBoxName = 'sw1_cases';
  static const caseDetailsBoxName = 'sw1_case_details';
  static const documentsBoxName = 'sw1_documents';
  static const reportsBoxName = 'sw1_reports';
  static const auditBoxName = 'sw1_audit';
  static const syncQueueBoxName = 'sw1_sync_queue';

  static Future<void> init() async {
    await Hive.initFlutter();
    await Future.wait([
      Hive.openBox<Map>(casesBoxName),
      Hive.openBox<Map>(caseDetailsBoxName),
      Hive.openBox<Map>(documentsBoxName),
      Hive.openBox<Map>(reportsBoxName),
      Hive.openBox<Map>(auditBoxName),
      Hive.openBox<Map>(syncQueueBoxName),
    ]);
  }

  static Box<Map> get cases => Hive.box<Map>(casesBoxName);
  static Box<Map> get caseDetails => Hive.box<Map>(caseDetailsBoxName);
  static Box<Map> get documents => Hive.box<Map>(documentsBoxName);
  static Box<Map> get reports => Hive.box<Map>(reportsBoxName);
  static Box<Map> get audit => Hive.box<Map>(auditBoxName);
  static Box<Map> get syncQueue => Hive.box<Map>(syncQueueBoxName);
}
