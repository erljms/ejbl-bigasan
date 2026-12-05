/// Immutable login/logout activity entry showing who signed in, when, and from where.
class LoginAuditModel {
  final String id;
  final String userId;
  final String userEmail;
  final String userFullName;
  final String userRole;
  final String eventType; // 'login' or 'logout'
  final String platform;
  final String? deviceInfo;
  final String locationLabel;
  final DateTime loggedAt;

  const LoginAuditModel({
    required this.id,
    required this.userId,
    required this.userEmail,
    required this.userFullName,
    required this.userRole,
    required this.eventType,
    required this.platform,
    this.deviceInfo,
    required this.locationLabel,
    required this.loggedAt,
  });

  bool get isLogin => eventType.toLowerCase() == 'login';

  factory LoginAuditModel.fromJson(Map<String, dynamic> json) {
    return LoginAuditModel(
      id: json['id'] as String,
      userId: json['user_id'] as String? ?? '',
      userEmail: json['user_email'] as String? ?? '',
      userFullName: json['user_full_name'] as String? ?? 'User',
      userRole: json['user_role'] as String? ?? 'staff',
      eventType: json['event_type'] as String? ?? 'login',
      platform: json['platform'] as String? ?? 'Unknown',
      deviceInfo: json['device_info'] as String?,
      locationLabel: json['location_label'] as String? ?? 'EJBL App',
      loggedAt: DateTime.parse(json['logged_at'] as String),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'user_id': userId,
      'user_email': userEmail,
      'user_full_name': userFullName,
      'user_role': userRole,
      'event_type': eventType,
      'platform': platform,
      'device_info': deviceInfo,
      'location_label': locationLabel,
      'logged_at': loggedAt.toIso8601String(),
    };
  }
}
