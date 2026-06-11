# SW1 Mobile — Flutter + Dart

Cliente móvil del proyecto. Consume la API FastAPI y WebSocket del backend.

## Estructura

```
lib/
├── core/
│   ├── config/app_config.dart   # URLs API y WebSocket
│   └── services/
│       ├── api_service.dart
│       ├── auth_service.dart    # JWT
│       └── websocket_service.dart
├── app.dart
└── main.dart
```

## Ejecutar

```bash
flutter pub get
flutter run
```

Ajusta `app_config.dart` según el entorno (emulador `10.0.2.2`, dispositivo físico = IP local).
