import '../../core/network/api_client.dart';
import '../datasources/demo_mock_datasource.dart';
import '../models/notification_model.dart';

class NotificationRepository {
  final ApiClient _api = ApiClient.instance;

  Future<({List<NotificationModel> items, int unreadCount})> fetchNotifications({
    String? type,
    bool unreadOnly = false,
    bool demoMode = false,
  }) async {
    if (demoMode) {
      return (
        items: DemoMockDatasource.notifications,
        unreadCount: DemoMockDatasource.notifications.where((n) => !n.isRead).length,
      );
    }
    final resp = await _api.getJson('/api/notifications', query: {
      if (type != null && type.isNotEmpty) 'type': type,
      if (unreadOnly) 'unread_only': 'true',
    });
    final items = (resp['items'] as List?)
            ?.map((e) => NotificationModel.fromJson((e as Map).cast<String, dynamic>()))
            .toList() ??
        const <NotificationModel>[];
    return (items: items, unreadCount: (resp['unread_count'] as num?)?.toInt() ?? 0);
  }

  Future<void> markRead(int notifId, {bool demoMode = false}) async {
    if (demoMode) return;
    await _api.postJson('/api/notifications/$notifId/read');
  }

  Future<void> markAllRead({bool demoMode = false}) async {
    if (demoMode) return;
    await _api.postJson('/api/notifications/read-all');
  }

  Future<Map<String, dynamic>> fetchPreferences({bool demoMode = false}) async {
    if (demoMode) return {'bus_started': true, 'bus_approaching': true, 'bus_arrived': true, 'bus_delayed': true, 'emergency_alert': true};
    final resp = await _api.getJson('/api/notifications/preferences');
    return (resp['preferences'] as Map?)?.cast<String, dynamic>() ?? {};
  }

  Future<Map<String, dynamic>> savePreferences(Map<String, bool> prefs, {bool demoMode = false}) async {
    if (demoMode) return prefs;
    final resp = await _api.postJson('/api/notifications/preferences', body: prefs);
    return (resp['preferences'] as Map?)?.cast<String, dynamic>() ?? prefs;
  }
}
