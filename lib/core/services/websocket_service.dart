import 'package:web_socket_channel/web_socket_channel.dart';

import '../config/app_config.dart';

class WebsocketService {
  WebSocketChannel? _channel;

  void connect({void Function(String message)? onMessage}) {
    _channel = WebSocketChannel.connect(Uri.parse(AppConfig.wsUrl));
    _channel!.stream.listen(
      (event) => onMessage?.call(event.toString()),
      onError: (_) => disconnect(),
      onDone: disconnect,
    );
  }

  void send(String message) => _channel?.sink.add(message);

  void disconnect() {
    _channel?.sink.close();
    _channel = null;
  }
}
