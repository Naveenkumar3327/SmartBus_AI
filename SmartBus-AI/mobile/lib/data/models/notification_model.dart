class NotificationModel {
  const NotificationModel({
    required this.id,
    required this.notificationType,
    required this.title,
    required this.message,
    this.severity = 'info',
    this.isRead = false,
    this.isSimulated = false,
    this.busId,
    this.tripId,
    this.createdAt,
  });

  final int id;
  final String notificationType;
  final String title;
  final String message;
  final String severity;
  final bool isRead;
  final bool isSimulated;
  final int? busId;
  final int? tripId;
  final String? createdAt;

  NotificationModel copyWith({bool? isRead}) => NotificationModel(
        id: id,
        notificationType: notificationType,
        title: title,
        message: message,
        severity: severity,
        isRead: isRead ?? this.isRead,
        isSimulated: isSimulated,
        busId: busId,
        tripId: tripId,
        createdAt: createdAt,
      );

  factory NotificationModel.fromJson(Map<String, dynamic> json) => NotificationModel(
        id: (json['id'] as num?)?.toInt() ?? 0,
        notificationType: json['notification_type']?.toString() ?? 'info',
        title: json['title']?.toString() ?? '',
        message: json['message']?.toString() ?? '',
        severity: json['severity']?.toString() ?? 'info',
        isRead: json['is_read'] as bool? ?? false,
        isSimulated: json['is_simulated'] as bool? ?? false,
        busId: (json['bus_id'] as num?)?.toInt(),
        tripId: (json['trip_id'] as num?)?.toInt(),
        createdAt: json['created_at']?.toString(),
      );
}

class EmergencyAlertModel {
  const EmergencyAlertModel({
    required this.id,
    required this.alertType,
    required this.message,
    required this.status,
    this.severity = 'critical',
    this.triggeredByName,
    this.triggeredByRole,
    this.busNumber,
    this.latitude,
    this.longitude,
    this.createdAt,
  });

  final int id;
  final String alertType;
  final String message;
  final String status;
  final String severity;
  final String? triggeredByName;
  final String? triggeredByRole;
  final String? busNumber;
  final double? latitude;
  final double? longitude;
  final String? createdAt;

  factory EmergencyAlertModel.fromJson(Map<String, dynamic> json) => EmergencyAlertModel(
        id: (json['id'] as num?)?.toInt() ?? 0,
        alertType: json['alert_type']?.toString() ?? 'sos',
        message: json['message']?.toString() ?? '',
        status: json['status']?.toString() ?? 'open',
        severity: json['severity']?.toString() ?? 'critical',
        triggeredByName: json['triggered_by_name']?.toString(),
        triggeredByRole: json['triggered_by_role']?.toString(),
        busNumber: json['bus_number']?.toString(),
        latitude: (json['latitude'] as num?)?.toDouble(),
        longitude: (json['longitude'] as num?)?.toDouble(),
        createdAt: json['created_at']?.toString(),
      );
}
