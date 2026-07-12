import 'dart:async';
import 'dart:convert';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:http/http.dart' as http;
import 'package:permission_handler/permission_handler.dart';

import '../config/app_config.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
}

class PushNotificationEvent {
  const PushNotificationEvent({required this.title, required this.body, required this.data});

  final String title;
  final String body;
  final Map<String, dynamic> data;

  String? get instanceId => data['instance_id']?.toString();
  String get type => data['type']?.toString() ?? '';
}

class PushNotificationService {
  PushNotificationService._();

  static final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  static final FlutterLocalNotificationsPlugin _localNotifications = FlutterLocalNotificationsPlugin();
  static final StreamController<PushNotificationEvent> _events = StreamController<PushNotificationEvent>.broadcast();
  static bool _initialized = false;

  static Stream<PushNotificationEvent> get events => _events.stream;

  static Future<void> initialize() async {
    if (_initialized || kIsWeb) return;
    await Firebase.initializeApp();
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

    await _localNotifications.initialize(
      const InitializationSettings(android: AndroidInitializationSettings('@mipmap/ic_launcher')),
      onDidReceiveNotificationResponse: (response) {
        final payload = response.payload;
        if (payload == null || payload.isEmpty) return;
        final decoded = jsonDecode(payload) as Map<String, dynamic>;
        _events.add(PushNotificationEvent(title: decoded['title']?.toString() ?? '', body: decoded['body']?.toString() ?? '', data: Map<String, dynamic>.from(decoded['data'] as Map? ?? const {})));
      },
    );

    await _localNotifications
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(const AndroidNotificationChannel('workflow_updates', 'Trámites', description: 'Actualizaciones de trámites SW1', importance: Importance.high));

    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      final status = await Permission.notification.request();
      if (!status.isGranted && !status.isLimited) {
        debugPrint('PushNotificationService: permiso de notificaciones denegado ($status)');
      }
    }

    await _messaging.requestPermission(alert: true, badge: true, sound: true);
    await _messaging.setForegroundNotificationPresentationOptions(alert: true, badge: true, sound: true);

    FirebaseMessaging.onMessage.listen((message) {
      final event = _eventFromMessage(message);
      _events.add(event);
      _showLocal(event);
    });
    FirebaseMessaging.onMessageOpenedApp.listen((message) => _events.add(_eventFromMessage(message)));
    final initial = await _messaging.getInitialMessage();
    if (initial != null) _events.add(_eventFromMessage(initial));
    _initialized = true;
  }

  static Future<String?> registerDeviceToken(String accessToken) async {
    if (kIsWeb) return null;
    final token = await _messaging.getToken();
    if (token == null) return null;
    await _sendToken(accessToken, token);
    _messaging.onTokenRefresh.listen((newToken) => _sendToken(accessToken, newToken));
    return token;
  }

  static Future<void> _sendToken(String accessToken, String token) async {
    final response = await http.post(
      Uri.parse('${AppConfig.apiUrl}/notifications/device-tokens'),
      headers: {'Authorization': 'Bearer $accessToken', 'Content-Type': 'application/json'},
      body: jsonEncode({'token': token, 'platform': 'android'}),
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      debugPrint('PushNotificationService: error registrando token FCM (${response.statusCode}): ${response.body}');
    }
  }

  static PushNotificationEvent _eventFromMessage(RemoteMessage message) {
    return PushNotificationEvent(
      title: message.notification?.title ?? message.data['title']?.toString() ?? 'SW1',
      body: message.notification?.body ?? message.data['body']?.toString() ?? 'Nueva actualización',
      data: Map<String, dynamic>.from(message.data),
    );
  }

  static Future<void> _showLocal(PushNotificationEvent event) async {
    await _localNotifications.show(
      DateTime.now().millisecondsSinceEpoch ~/ 1000,
      event.title,
      event.body,
      const NotificationDetails(android: AndroidNotificationDetails('workflow_updates', 'Trámites', channelDescription: 'Actualizaciones de trámites SW1', importance: Importance.high, priority: Priority.high)),
      payload: jsonEncode({'title': event.title, 'body': event.body, 'data': event.data}),
    );
  }
}
