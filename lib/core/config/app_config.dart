/// Conexiones con el backend FastAPI.
///
/// Production defaults require TLS. Local development must opt in explicitly:
/// `--dart-define=API_BASE_URL=http://10.0.2.2:8000`
/// `--dart-define=WS_URL=ws://10.0.2.2:8000/ws`
class AppConfig {
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://api.example.com',
  );
  static const String apiV1Prefix = '/api/v1';
  static const String wsUrl = String.fromEnvironment(
    'WS_URL',
    defaultValue: 'wss://api.example.com/ws',
  );
  static const bool enableOfflineCache = true;
  static const int maxSyncRetries = 3;
  static const Duration cacheTtl = Duration(hours: 24);

  static String get apiUrl => '$apiBaseUrl$apiV1Prefix';
}
