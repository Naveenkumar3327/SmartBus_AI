import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;
import '../../data/models/bus_snapshot_model.dart';
import '../../data/models/notification_model.dart';
import 'api_client.dart';

/// Real-time Socket.IO telemetry & alert client matching backend `events.py`.
class SocketService {
  SocketService._();
  static final SocketService instance = SocketService._();

  io.Socket? _socket;
  bool _isConnected = false;

  final _connectionController = StreamController<bool>.broadcast();
  final _busLocationController = StreamController<BusSnapshotModel>.broadcast();
  final _emergencyController = StreamController<EmergencyAlertModel>.broadcast();
  final _errorController = StreamController<String>.broadcast();

  Stream<bool> get connectionStream => _connectionController.stream;
  Stream<BusSnapshotModel> get busLocationStream => _busLocationController.stream;
  Stream<EmergencyAlertModel> get emergencyStream => _emergencyController.stream;
  Stream<String> get errorStream => _errorController.stream;
  bool get isConnected => _isConnected;

  void connect({String? baseUrl, String? authToken}) {
    disconnect();
    final url = baseUrl ?? ApiClient.instance.baseUrl;
    final token = authToken ?? ApiClient.instance.authToken;
    if (token == null || token.isEmpty) return;

    final builder = io.OptionBuilder()
        .setTransports(['websocket', 'polling'])
        .setQuery({'token': token})
        .setAuth({'token': token})
        .setExtraHeaders({'Authorization': 'Bearer $token'})
        .enableReconnection()
        .setReconnectionDelay(2000)
        .disableAutoConnect();

    _socket = io.io(url, builder.build());

    _socket!.onConnect((_) {
      _isConnected = true;
      _connectionController.add(true);
    });

    _socket!.onDisconnect((_) {
      _isConnected = false;
      _connectionController.add(false);
    });

    _socket!.onConnectError((err) {
      _isConnected = false;
      _connectionController.add(false);
      debugPrint('Socket connect error: $err');
    });

    _socket!.on('bus:location_update', (data) {
      if (data is Map) {
        try {
          _busLocationController.add(BusSnapshotModel.fromJson(data.cast<String, dynamic>()));
        } catch (e) {
          debugPrint('Failed parsing bus:location_update: $e');
        }
      }
    });

    _socket!.on('emergency:new', (data) {
      if (data is Map) {
        try {
          _emergencyController.add(EmergencyAlertModel.fromJson(data.cast<String, dynamic>()));
        } catch (e) {
          debugPrint('Failed parsing emergency:new: $e');
        }
      }
    });

    _socket!.on('socket:error', (data) {
      if (data is Map && data['error'] != null) {
        _errorController.add(data['error'].toString());
      }
    });

    _socket!.connect();
  }

  void subscribeBus(int busId) {
    _socket?.emit('subscribe_bus', {'bus_id': busId});
  }

  void unsubscribeBus(int busId) {
    _socket?.emit('unsubscribe_bus', {'bus_id': busId});
  }

  void emitDriverGps({
    required double latitude,
    required double longitude,
    double speedKmh = 0.0,
    double heading = 0.0,
    double? accuracyM,
  }) {
    _socket?.emit('driver:gps_update', {
      'latitude': latitude,
      'longitude': longitude,
      'speed_kmh': speedKmh,
      'heading': heading,
      'accuracy_m': ?accuracyM,
    });
  }

  void disconnect() {
    _isConnected = false;
    _socket?.dispose();
    _socket = null;
    _connectionController.add(false);
  }
}
