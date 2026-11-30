class SaleItemModel {
  final String id;
  final String saleId;
  final String riceVarietyId;
  final String riceVarietyCode;
  final String riceVarietyName;
  final String unit; // 'sack' or 'kg'
  final double qtyInput;
  final double unitQtyKg;
  final double totalKg;
  final double appliedPricePerKg;
  final bool isPriceOverridden;
  final double lineTotal;
  final double itemCogs;

  SaleItemModel({
    required this.id,
    required this.saleId,
    required this.riceVarietyId,
    required this.riceVarietyCode,
    required this.riceVarietyName,
    required this.unit,
    required this.qtyInput,
    this.unitQtyKg = 25.0,
    required this.totalKg,
    required this.appliedPricePerKg,
    this.isPriceOverridden = false,
    required this.lineTotal,
    this.itemCogs = 0.0,
  });

  factory SaleItemModel.fromJson(Map<String, dynamic> json) {
    return SaleItemModel(
      id: json['id'] as String,
      saleId: json['sale_id'] as String? ?? '',
      riceVarietyId: json['rice_variety_id'] as String,
      riceVarietyCode: json['rice_variety_code'] as String? ?? '',
      riceVarietyName: json['rice_variety_name'] as String? ?? '',
      unit: json['unit'] as String,
      qtyInput: (json['qty_input'] as num).toDouble(),
      unitQtyKg: (json['unit_qty_kg'] as num?)?.toDouble() ?? 25.0,
      totalKg: (json['total_kg'] as num).toDouble(),
      appliedPricePerKg: (json['applied_price_per_kg'] as num).toDouble(),
      isPriceOverridden: json['is_price_overridden'] as bool? ?? false,
      lineTotal: (json['line_total'] as num).toDouble(),
      itemCogs: (json['item_cogs'] as num?)?.toDouble() ?? 0.0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'sale_id': saleId,
      'rice_variety_id': riceVarietyId,
      'rice_variety_code': riceVarietyCode,
      'rice_variety_name': riceVarietyName,
      'unit': unit,
      'qty_input': qtyInput,
      'unit_qty_kg': unitQtyKg,
      'total_kg': totalKg,
      'applied_price_per_kg': appliedPricePerKg,
      'is_price_overridden': isPriceOverridden,
      'line_total': lineTotal,
      'item_cogs': itemCogs,
    };
  }
}

class SaleModel {
  final String id;
  final String invoiceType; // 'SI' or 'NSI'
  final String invoiceNo;   // 'SI 1042' or 'NSI-0217'
  final DateTime saleDate;
  final String fulfillmentType; // 'walk_in' or 'delivery'
  final double deliveryFee;
  final double subtotal;
  final double totalAmount;
  final double totalCogs;
  final bool isConsignment;
  final String? consignmentClientId;
  final String? consignmentClientName;
  final String paymentMethod; // 'cash', 'gcash', 'others'
  final String paymentStatus; // 'paid', 'partial', 'unpaid'
  final double amountPaid;
  final String status;        // 'active', 'voided'
  final String? createdBy;
  final List<SaleItemModel> items;

  SaleModel({
    required this.id,
    required this.invoiceType,
    required this.invoiceNo,
    required this.saleDate,
    required this.fulfillmentType,
    this.deliveryFee = 0.0,
    required this.subtotal,
    required this.totalAmount,
    this.totalCogs = 0.0,
    this.isConsignment = false,
    this.consignmentClientId,
    this.consignmentClientName,
    required this.paymentMethod,
    this.paymentStatus = 'paid',
    double? amountPaid,
    this.status = 'active',
    this.createdBy,
    this.items = const [],
  }) : amountPaid = amountPaid ?? (paymentStatus == 'paid' ? totalAmount : 0.0);

  bool get isVoided => status == 'voided';
  bool get isSI => invoiceType == 'SI';
  double get grossProfit => totalAmount - totalCogs;
  double get remainingBalance =>
      (totalAmount - amountPaid).clamp(0.0, double.infinity);

  factory SaleModel.fromJson(Map<String, dynamic> json) {
    return SaleModel(
      id: json['id'] as String,
      invoiceType: json['invoice_type'] as String,
      invoiceNo: json['invoice_no'] as String,
      saleDate: DateTime.parse(json['sale_date'] as String),
      fulfillmentType: json['fulfillment_type'] as String? ?? 'walk_in',
      deliveryFee: (json['delivery_fee'] as num?)?.toDouble() ?? 0.0,
      subtotal: (json['subtotal'] as num).toDouble(),
      totalAmount: (json['total_amount'] as num).toDouble(),
      totalCogs: (json['total_cogs'] as num?)?.toDouble() ?? 0.0,
      isConsignment: json['is_consignment'] as bool? ?? false,
      consignmentClientId: json['consignment_client_id'] as String?,
      consignmentClientName: json['consignment_client_name'] as String?,
      paymentMethod: json['payment_method'] as String? ?? 'cash',
      paymentStatus: json['payment_status'] as String? ?? 'paid',
      status: json['status'] as String? ?? 'active',
      createdBy: json['created_by'] as String?,
      items: (json['items'] as List<dynamic>?)
              ?.map((e) => SaleItemModel.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'invoice_type': invoiceType,
      'invoice_no': invoiceNo,
      'sale_date': saleDate.toIso8601String(),
      'fulfillment_type': fulfillmentType,
      'delivery_fee': deliveryFee,
      'subtotal': subtotal,
      'total_amount': totalAmount,
      'total_cogs': totalCogs,
      'is_consignment': isConsignment,
      'consignment_client_id': consignmentClientId,
      'consignment_client_name': consignmentClientName,
      'payment_method': paymentMethod,
      'payment_status': paymentStatus,
      'status': status,
      'created_by': createdBy,
      'items': items.map((i) => i.toJson()).toList(),
    };
  }
}
