class BirEntryModel {
  final String id;
  final String bookType; // 'GL', 'CRJ', 'CDJ', 'GJ'
  final DateTime entryDate;
  final String accountTitle;
  final double debit;
  final double credit;
  final String sourceRef;
  final bool isManualEntry;

  BirEntryModel({
    required this.id,
    required this.bookType,
    required this.entryDate,
    required this.accountTitle,
    this.debit = 0.0,
    this.credit = 0.0,
    required this.sourceRef,
    this.isManualEntry = false,
  });

  factory BirEntryModel.fromJson(Map<String, dynamic> json) {
    return BirEntryModel(
      id: json['id'] as String,
      bookType: json['book_type'] as String,
      entryDate: DateTime.parse(json['entry_date'] as String),
      accountTitle: json['account_title'] as String,
      debit: (json['debit'] as num?)?.toDouble() ?? 0.0,
      credit: (json['credit'] as num?)?.toDouble() ?? 0.0,
      sourceRef: json['source_ref'] as String,
      isManualEntry: json['is_manual_entry'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'book_type': bookType,
      'entry_date': entryDate.toIso8601String(),
      'account_title': accountTitle,
      'debit': debit,
      'credit': credit,
      'source_ref': sourceRef,
      'is_manual_entry': isManualEntry,
    };
  }
}

class CapitalEntryModel {
  final String id;
  final DateTime entryDate;
  final String entryType; // 'contribution' or 'withdrawal'
  final double amount;
  final String description;

  CapitalEntryModel({
    required this.id,
    required this.entryDate,
    required this.entryType,
    required this.amount,
    required this.description,
  });

  factory CapitalEntryModel.fromJson(Map<String, dynamic> json) {
    return CapitalEntryModel(
      id: json['id'] as String,
      entryDate: DateTime.parse(json['entry_date'] as String),
      entryType: json['entry_type'] as String,
      amount: (json['amount'] as num).toDouble(),
      description: json['description'] as String,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'entry_date': entryDate.toIso8601String(),
      'entry_type': entryType,
      'amount': amount,
      'description': description,
    };
  }
}
