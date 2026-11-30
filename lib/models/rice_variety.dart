class RiceVariety {
  final String id;
  final String code;
  final String name;
  final double wholesaleSackPrice;
  final double retailSackPrice;
  final double wholesaleKgPrice;
  final double retailKgPrice;
  final double orderingPointKg;
  final double sackWeightKg;
  final double currentStockKg;
  final bool isActive;

  RiceVariety({
    required this.id,
    required this.code,
    required this.name,
    required this.wholesaleSackPrice,
    required this.retailSackPrice,
    double? wholesaleKgPrice,
    required this.retailKgPrice,
    required this.orderingPointKg,
    this.sackWeightKg = 25.0,
    this.currentStockKg = 0.0,
    this.isActive = true,
  }) : wholesaleKgPrice = wholesaleKgPrice ??
            (sackWeightKg > 0 ? wholesaleSackPrice / sackWeightKg : 0.0);

  bool get isLowStock => currentStockKg <= orderingPointKg;
  double get sacksEquivalent => currentStockKg / sackWeightKg;

  RiceVariety copyWith({
    String? id,
    String? code,
    String? name,
    double? wholesaleSackPrice,
    double? retailSackPrice,
    double? wholesaleKgPrice,
    double? retailKgPrice,
    double? orderingPointKg,
    double? sackWeightKg,
    double? currentStockKg,
    bool? isActive,
  }) {
    return RiceVariety(
      id: id ?? this.id,
      code: code ?? this.code,
      name: name ?? this.name,
      wholesaleSackPrice: wholesaleSackPrice ?? this.wholesaleSackPrice,
      retailSackPrice: retailSackPrice ?? this.retailSackPrice,
      wholesaleKgPrice: wholesaleKgPrice ?? this.wholesaleKgPrice,
      retailKgPrice: retailKgPrice ?? this.retailKgPrice,
      orderingPointKg: orderingPointKg ?? this.orderingPointKg,
      sackWeightKg: sackWeightKg ?? this.sackWeightKg,
      currentStockKg: currentStockKg ?? this.currentStockKg,
      isActive: isActive ?? this.isActive,
    );
  }

  factory RiceVariety.fromJson(Map<String, dynamic> json) {
    final wholesaleSack = (json['wholesale_sack_price'] as num).toDouble();
    final sackWt = (json['sack_weight_kg'] as num?)?.toDouble() ?? 25.0;
    return RiceVariety(
      id: (json['id'] ?? json['rice_variety_id']) as String,
      code: json['code'] as String,
      name: json['name'] as String,
      wholesaleSackPrice: wholesaleSack,
      retailSackPrice: (json['retail_sack_price'] as num).toDouble(),
      wholesaleKgPrice: (json['wholesale_kg_price'] as num?)?.toDouble() ??
          (sackWt > 0 ? wholesaleSack / sackWt : 0.0),
      retailKgPrice: (json['retail_kg_price'] as num).toDouble(),
      orderingPointKg: (json['ordering_point_kg'] as num).toDouble(),
      sackWeightKg: sackWt,
      currentStockKg:
          ((json['current_stock_kg'] ?? json['total_remaining_kg']) as num?)
                  ?.toDouble() ??
              0.0,
      isActive: json['is_active'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'code': code,
      'name': name,
      'wholesale_sack_price': wholesaleSackPrice,
      'retail_sack_price': retailSackPrice,
      'wholesale_kg_price': wholesaleKgPrice,
      'retail_kg_price': retailKgPrice,
      'ordering_point_kg': orderingPointKg,
      'sack_weight_kg': sackWeightKg,
      'current_stock_kg': currentStockKg,
      'is_active': isActive,
    };
  }
}
