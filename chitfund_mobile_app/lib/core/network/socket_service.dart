import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;
import '../config/app_config.dart';
import '../storage/secure_storage_service.dart';

/// Direct port of frontend/src/context/RealtimeContext.jsx
class SocketService {
  SocketService._();
  static final SocketService instance = SocketService._();

  io.Socket? _socket;
  final StreamController<bool> _connectionController = StreamController<bool>.broadcast();
  final StreamController<Map<String, dynamic>> _notificationController =
      StreamController<Map<String, dynamic>>.broadcast();
  final Map<String, Set<void Function(Map<String, dynamic>)>> _subscribers = {};
  final Map<String, Timer> _debounceTimers = {};

  bool _isConnected = false;
  bool get isConnected => _isConnected;

  Stream<bool> get connectionStream => _connectionController.stream;
  Stream<Map<String, dynamic>> get notificationStream => _notificationController.stream;

  static const List<String> _entities = [
    'collections',
    'groups',
    'members',
    'agents',
    'day_closing',
    'leaves',
    'collection_edits',
    'commissions',
    'tracking',
    'auctions',
    'loans',
    'schemes',
    'customers',
    'users',
  ];

  Future<void> connectIfAuthenticated() async {
    final token = await SecureStorageService.getToken();
    if (token == null || token.isEmpty) {
      disconnect();
      return;
    }

    if (_socket != null) {
      _socket!.dispose();
      _socket = null;
    }

    final socket = io.io(
      AppConfig.socketUrl,
      io.OptionBuilder()
          .setTransports(['polling', 'websocket'])
          .setAuth({'token': token})
          .enableReconnection()
          .setReconnectionDelay(1000)
          .setReconnectionDelayMax(5000)
          .setTimeout(10000)
          .build(),
    );

    socket.onConnect((_) {
      _isConnected = true;
      _connectionController.add(true);
      _triggerCatchUp();
    });

    socket.onDisconnect((_) {
      _isConnected = false;
      _connectionController.add(false);
    });

    socket.onConnectError((_) {
      _isConnected = false;
      _connectionController.add(false);
    });

    socket.on('notification:new', (data) {
      if (data is Map) {
        _notificationController.add(Map<String, dynamic>.from(data));
      }
    });

    socket.on('sync:event', (payload) {
      if (payload is Map) {
        _dispatchSync(Map<String, dynamic>.from(payload));
      }
    });

    for (final ent in _entities) {
      socket.on('sync:$ent', (payload) {
        if (payload is Map) {
          _dispatchSync(Map<String, dynamic>.from(payload));
        } else {
          _dispatchSync({'entity': ent});
        }
      });
    }

    _socket = socket;
  }

  void _dispatchSync(Map<String, dynamic> payload) {
    final entity = payload['entity']?.toString() ?? '';
    if (entity.isEmpty) return;
    final business = payload['business']?.toString();

    final keys = <String>[entity];
    if (business == 'interest') keys.add('finlend:$entity');
    if (business == 'chitfund') keys.add('chitfund:$entity');

    for (final key in keys) {
      final listeners = _subscribers[key];
      if (listeners != null && listeners.isNotEmpty) {
        _debounceTimers[key]?.cancel();
        _debounceTimers[key] = Timer(const Duration(milliseconds: 120), () {
          for (final fn in List.of(listeners)) {
            try {
              fn(payload);
            } catch (e) {
              debugPrint('Realtime listener error ($key): $e');
            }
          }
        });
      }
    }
  }

  void _triggerCatchUp() {
    Timer(const Duration(milliseconds: 200), () {
      for (final listeners in _subscribers.values) {
        for (final fn in List.of(listeners)) {
          try {
            fn(const {'isReconnect': true});
          } catch (_) {}
        }
      }
    });
  }

  VoidCallback subscribe(List<String> entities, void Function(Map<String, dynamic>) callback) {
    for (final ent in entities) {
      _subscribers.putIfAbsent(ent, () => {}).add(callback);
    }
    return () {
      for (final ent in entities) {
        _subscribers[ent]?.remove(callback);
      }
    };
  }

  void disconnect() {
    for (final t in _debounceTimers.values) {
      t.cancel();
    }
    _debounceTimers.clear();
    _socket?.dispose();
    _socket = null;
    _isConnected = false;
    _connectionController.add(false);
  }
}
