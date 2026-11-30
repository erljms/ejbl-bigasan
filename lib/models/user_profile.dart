enum UserRole { staff, manager, admin }

class UserProfile {
  final String id;
  final String fullName;
  final UserRole role;
  final String email;
  final String phone;
  final String storeAddress;
  final bool isActive;

  UserProfile({
    required this.id,
    required this.fullName,
    required this.role,
    required this.email,
    this.phone = '+63 917 555 0186',
    this.storeAddress = 'Blk 9 Lot 1, Phase 5E, Verdantpoint, San Isidro, Rodriguez, Rizal',
    this.isActive = true,
  });

  bool get isStaff => role == UserRole.staff;
  bool get isManager => role == UserRole.manager;
  bool get isAdmin => role == UserRole.admin;

  bool get canOverridePrice => role == UserRole.manager || role == UserRole.admin;
  bool get canVoidTransactions => role == UserRole.manager || role == UserRole.admin;
  bool get canReceiveStock => role == UserRole.manager || role == UserRole.admin;
  bool get canAccessBusinessRecords => role == UserRole.manager || role == UserRole.admin;
  bool get canEditBusinessRecords => role == UserRole.admin;
  bool get canAccessBIRBooks => role == UserRole.admin;
  bool get canAccessCapital => role == UserRole.admin;

  String get roleDisplayName {
    switch (role) {
      case UserRole.staff:
        return 'Employee / Staff';
      case UserRole.manager:
        return 'Store Manager';
      case UserRole.admin:
        return 'Admin / Owner';
    }
  }

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      id: json['id'] as String,
      fullName: json['full_name'] as String,
      role: UserRole.values.firstWhere(
        (e) => e.name == json['role'],
        orElse: () => UserRole.staff,
      ),
      email: json['email'] as String? ?? '',
      phone: json['phone'] as String? ?? '+63 917 555 0186',
      storeAddress: json['store_address'] as String? ?? 'Blk 9 Lot 1, Phase 5E, Verdantpoint, San Isidro, Rodriguez, Rizal',
      isActive: json['is_active'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'full_name': fullName,
      'role': role.name,
      'email': email,
      'phone': phone,
      'store_address': storeAddress,
      'is_active': isActive,
    };
  }
}
