import 'package:flutter/material.dart';

import 'app.dart';
import 'core/offline/offline_store.dart';
import 'core/services/push_notification_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await OfflineStore.init();
  await PushNotificationService.initialize();
  runApp(const Sw1App());
}
