class UserModel {
  const UserModel({
    required this.id,
    required this.email,
    required this.username,
    required this.fullName,
    required this.role,
    this.phone,
    this.avatarColor = '#2563EB',
    this.isActive = true,
    this.notificationPreferences = const {},
    this.createdAt,
    this.lastLoginAt,
  });

  final int id;
  final String email;
  final String username;
  final String fullName;
  final String role;
  final String? phone;
  final String avatarColor;
  final bool isActive;
  final Map<String, dynamic> notificationPreferences;
  final String? createdAt;
  final String? lastLoginAt;

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      email: json['email']?.toString() ?? '',
      username: json['username']?.toString() ?? '',
      fullName: json['full_name']?.toString() ?? 'SmartBus User',
      role: (json['role']?.toString() ?? 'student').toLowerCase(),
      phone: json['phone']?.toString(),
      avatarColor: json['avatar_color']?.toString() ?? '#2563EB',
      isActive: json['is_active'] as bool? ?? true,
      notificationPreferences: (json['notification_preferences'] as Map?)?.cast<String, dynamic>() ?? {},
      createdAt: json['created_at']?.toString(),
      lastLoginAt: json['last_login_at']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'email': email,
        'username': username,
        'full_name': fullName,
        'role': role,
        'phone': phone,
        'avatar_color': avatarColor,
        'is_active': isActive,
        'notification_preferences': notificationPreferences,
        'created_at': createdAt,
        'last_login_at': lastLoginAt,
      };
}
