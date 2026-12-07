import 'dart:async';
import 'package:flutter/material.dart';
import '../../core/network/socket_service.dart';
import '../../data/models/notification_model.dart';
import '../../data/repositories/notification_repository.dart';

class NotificationsProvider extends ChangeNotifier {
  final NotificationRepository _repo = NotificationRepository();
  StreamSubscription<EmergencyAlertModel>? _emergencySub;

  List<NotificationModel> _items = [];
  int _unreadCount = 0;
  bool _isLoading = false;
  String? _error;
  String _filterType = 'all';

  List<NotificationModel> get items => _items;
  int get unreadCount => _unreadCount;
  bool get isLoading => _isLoading;
  String? get error => _error;
  String get filterType => _filterType;

  void attachSocketListener() {
    _emergencySub?.cancel();
    _emergencySub = SocketService.instance.emergencyStream.listen((alert) {
      final notif = NotificationModel(
        id: DateTime.now().millisecondsSinceEpoch,
        notificationType: 'emergency_alert',
        title: 'SOS: ${alert.alertType.toUpperCase()} (${alert.busNumber ?? "Fleet"})',
        message: alert.message,
        severity: 'danger',
        isRead: false,
        createdAt: alert.createdAt,
      );
      _items = [notif, ..._items];
      _unreadCount += 1;
      notifyListeners();
    });
  }

  Future<void> load({String? filterType, bool demoMode = false}) async {
    if (filterType != null) _filterType = filterType;
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      final res = await _repo.fetchNotifications(
        type: _filterType == 'all' ? null : _filterType,
        demoMode: demoMode,
      );
      _items = res.items;
      _unreadCount = res.unreadCount;
    } catch (e) {
      _error = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> markRead(int notifId, {bool demoMode = false}) async {
    await _repo.markRead(notifId, demoMode: demoMode);
    _items = _items.map((n) => n.id == notifId ? n.copyWith(isRead: true) : n).toList();
    _unreadCount = _items.where((n) => !n.isRead).length;
    notifyListeners();
  }

  Future<void> markAllRead({bool demoMode = false}) async {
    await _repo.markAllRead(demoMode: demoMode);
    _items = _items.map((n) => n.copyWith(isRead: true)).toList();
    _unreadCount = 0;
    notifyListeners();
  }

  @override
  void dispose() {
    _emergencySub?.cancel();
    super.dispose();
  }
}
