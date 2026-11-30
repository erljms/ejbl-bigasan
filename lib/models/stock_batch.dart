class StockBatch {
  final String id;
  final String riceVarietyId;
  final String? supplierId;
  final String batchNo;
  final DateTime receivedDate;
  final double initialKg;
  final double remainingKg;
  final double unitCostPerKg; // Puhunan per kg
  final String? expenseId;
  final String status; // 'active', 'depleted'

  StockBatch({
    required this.id,
    required this.riceVarietyId,
    this.supplierId,
    required this.batchNo,
    required this.receivedDate,
    required this.initialKg,
    required this.remainingKg,
    required this.unitCostPerKg,
    this.expenseId,
    this.status = 'active',
  });

  bool get isDepleted => remainingKg <= 0 || status == 'depleted';
  double get totalInitialCost => initialKg * unitCostPerKg;
  double get totalRemainingCost => remainingKg * unitCostPerKg;

  factory StockBatch.fromJson(Map<String, dynamic> json) {
    return StockBatch(
      id: json['id'] as String,
      riceVarietyId: json['rice_variety_id'] as String,
      supplierId: json['supplier_id'] as String?,
      batchNo: json['batch_no'] as String,
      receivedDate: DateTime.parse(json['received_date'] as String),
      initialKg: (json['initial_kg'] as num).toDouble(),
      remainingKg: (json['remaining_kg'] as num).toDouble(),
      unitCostPerKg: (json['unit_cost_per_kg'] as num).toDouble(),
      expenseId: json['expense_id'] as String?,
      status: json['status'] as String? ?? 'active',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'rice_variety_id': riceVarietyId,
      'supplier_id': supplierId,
      'batch_no': batchNo,
      'received_date': receivedDate.toIso8601String(),
      'initial_kg': initialKg,
      'remaining_kg': remainingKg,
      'unit_cost_per_kg': unitCostPerKg,
      'expense_id': expenseId,
      'status': status,
    };
  }
}
