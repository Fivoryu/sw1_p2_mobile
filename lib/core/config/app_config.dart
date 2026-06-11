/// Conexiones con el backend FastAPI.
///
/// - Emulador Android: usar `10.0.2.2` en lugar de `localhost`.
/// - Dispositivo físico: IP de la máquina en la red local.
class AppConfig {
  static const String apiBaseUrl = 'http://192.168.0.13:8001';
  static const String apiV1Prefix = '/api/v1';
  static const String wsUrl = 'ws://192.168.0.13:8001/ws';
  static const bool enableOfflineCache = true;
  static const int maxSyncRetries = 3;
  static const Duration cacheTtl = Duration(hours: 24);

  static String get apiUrl => '$apiBaseUrl$apiV1Prefix';
}
