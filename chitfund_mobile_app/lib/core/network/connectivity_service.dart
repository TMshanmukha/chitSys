import 'dart:async';
import 'dart:math';
import 'package:connectivity_plus/connectivity_plus.dart';

/// App-wide connectivity monitor + client idempotency key generator.
class ConnectivityService {
  ConnectivityService._();
  static final ConnectivityService instance = ConnectivityService._();

  final Connectivity _connectivity = Connectivity();
  final StreamController<bool> _controller = StreamController<bool>.broadcast();
  StreamSubscription<List<ConnectivityResult>>? _sub;
  bool _isOnline = true;
  bool _initialized = false;

  bool get isOnline => _isOnline;
  Stream<bool> get onStatusChanged => _controller.stream;

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;
    try {
      final results = await _connectivity.checkConnectivity();
      _setStatus(_hasNetwork(results));
      _sub = _connectivity.onConnectivityChanged.listen((results) {
        _setStatus(_hasNetwork(results));
      });
    } catch (_) {
      _isOnline = true;
    }
  }

  bool _hasNetwork(List<ConnectivityResult> results) {
    if (results.isEmpty) return false;
    return results.any((r) => r != ConnectivityResult.none);
  }

  void _setStatus(bool online) {
    if (_isOnline != online) {
      _isOnline = online;
      if (!_controller.isClosed) _controller.add(online);
    }
  }

  void setOnlineForTesting(bool online) => _setStatus(online);

  /// Generates a unique client idempotency token for money submission endpoints.
  static String generateIdempotencyKey([String prefix = 'txn']) {
    final ts = DateTime.now().millisecondsSinceEpoch;
    final rand = Random.secure().nextInt(0xFFFFFF).toRadixString(16).padLeft(6, '0');
    return '$prefix-$ts-$rand';
  }

  void dispose() {
    _sub?.cancel();
    _controller.close();
  }
}
