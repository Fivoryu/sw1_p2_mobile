import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';

class ConnectivityService {
  ConnectivityService({Connectivity? connectivity}) : _connectivity = connectivity ?? Connectivity();

  final Connectivity _connectivity;
  final _controller = StreamController<bool>.broadcast();
  StreamSubscription<List<ConnectivityResult>>? _subscription;

  Stream<bool> get isOnlineStream => _controller.stream;

  Future<bool> isOnline() async {
    final result = await _connectivity.checkConnectivity();
    return _hasConnection(result);
  }

  Future<void> start() async {
    _controller.add(await isOnline());
    _subscription = _connectivity.onConnectivityChanged.listen((result) {
      _controller.add(_hasConnection(result));
    });
  }

  bool _hasConnection(List<ConnectivityResult> result) {
    return result.any((item) => item != ConnectivityResult.none);
  }

  Future<void> dispose() async {
    await _subscription?.cancel();
    await _controller.close();
  }
}
