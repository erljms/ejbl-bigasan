class ConsignmentClient {
  final String id;
  final String businessName;
  final String contactPerson;
  final String contactInfo;
  final String paymentTerms;
  final double totalBalance;
  final bool isActive;

  ConsignmentClient({
    required this.id,
    required this.businessName,
    required this.contactPerson,
    required this.contactInfo,
    this.paymentTerms = '15 days',
    this.totalBalance = 0.0,
    this.isActive = true,
  });

  factory ConsignmentClient.fromJson(Map<String, dynamic> json) {
    return ConsignmentClient(
      id: json['id'] as String,
      businessName: json['business_name'] as String,
      contactPerson: (json['contact_person'] as String?) ??
          (json['notes'] as String?) ??
          '',
      contactInfo: json['contact_info'] as String? ?? '',
      paymentTerms: (json['payment_terms'] as String?) ??
          (json['payment_schedule'] as String?) ??
          'Every Sunday',
      totalBalance: (json['total_balance'] as num?)?.toDouble() ?? 0.0,
      isActive: json['is_active'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'business_name': businessName,
      'contact_person': contactPerson,
      'contact_info': contactInfo,
      'payment_terms': paymentTerms,
      'total_balance': totalBalance,
      'is_active': isActive,
    };
  }
}
