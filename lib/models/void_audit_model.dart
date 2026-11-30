class VoidAuditModel {
  final String id;
  final String recordType;
  final String recordId;
  final dynamic originalSnapshot;
  final String reason;
  final String? voidedById;
  final String voidedByName;
  final DateTime voidedAt;

  VoidAuditModel({
    required this.id,
    required this.recordType,
    required this.recordId,
    required this.originalSnapshot,
    required this.reason,
    this.voidedById,
    required this.voidedByName,
    required this.voidedAt,
  });

  factory VoidAuditModel.fromJson(Map<String, dynamic> json) {
    return VoidAuditModel(
      id: json['id'] as String,
      recordType: json['record_type'] as String,
      recordId: json['record_id'] as String,
      originalSnapshot: json['original_snapshot'] ?? {},
      reason: json['reason'] as String,
      voidedById: json['voided_by_id'] as String?,
      voidedByName: json['voided_by_name'] as String? ?? 'Manager',
      voidedAt: DateTime.parse(json['voided_at'] as String),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'record_type': recordType,
      'record_id': recordId,
      'original_snapshot': originalSnapshot,
      'reason': reason,
      'voided_by_id': voidedById,
      'voided_by_name': voidedByName,
      'voided_at': voidedAt.toIso8601String(),
    };
  }
}
