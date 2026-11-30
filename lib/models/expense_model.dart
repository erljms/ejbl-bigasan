class ExpenseModel {
  final String id;
  final DateTime expenseDate;
  final String invoiceNo;
  final String category; // 'OPEX', 'COGS', 'PERMIT', 'DRAW', 'FUEL', 'SUPPLIES', 'UTILITIES'
  final String description;
  final String paymentMethod; // 'cash', 'gcash', 'bank'
  final double amount;
  final String status; // 'active', 'voided'
  final String? createdBy;

  ExpenseModel({
    required this.id,
    required this.expenseDate,
    required this.invoiceNo,
    required this.category,
    required this.description,
    required this.paymentMethod,
    required this.amount,
    this.status = 'active',
    this.createdBy,
  });

  bool get isVoided => status == 'voided';
  bool get isCOGS => category == 'COGS';

  factory ExpenseModel.fromJson(Map<String, dynamic> json) {
    return ExpenseModel(
      id: json['id'] as String,
      expenseDate: DateTime.parse(json['expense_date'] as String),
      invoiceNo: json['invoice_no'] as String,
      category: json['category'] as String,
      description: json['description'] as String,
      paymentMethod: json['payment_method'] as String,
      amount: (json['amount'] as num).toDouble(),
      status: json['status'] as String? ?? 'active',
      createdBy: json['created_by'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'expense_date': expenseDate.toIso8601String(),
      'invoice_no': invoiceNo,
      'category': category,
      'description': description,
      'payment_method': paymentMethod,
      'amount': amount,
      'status': status,
      'created_by': createdBy,
    };
  }
}
