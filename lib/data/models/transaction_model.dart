class TransactionRecord {
  final int? id;
  final int walletId;
  final int? categoryId;
  final String type; // 'income', 'expense', 'transfer'
  final double amount;
  final DateTime date;
  final String? note;
  final int? destinationWalletId;

  // Joined presentation fields (optional)
  final String? walletName;
  final String? destinationWalletName;
  final String? categoryName;
  final String? categoryIcon;
  final int? categoryColor;

  TransactionRecord({
    this.id,
    required this.walletId,
    this.categoryId,
    required this.type,
    required this.amount,
    required this.date,
    this.note,
    this.destinationWalletId,
    this.walletName,
    this.destinationWalletName,
    this.categoryName,
    this.categoryIcon,
    this.categoryColor,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'wallet_id': walletId,
      'category_id': categoryId,
      'type': type,
      'amount': amount,
      'date': date.toIso8601String(),
      'note': note,
      'destination_wallet_id': destinationWalletId,
    };
  }

  factory TransactionRecord.fromMap(Map<String, dynamic> map) {
    return TransactionRecord(
      id: map['id'] as int?,
      walletId: map['wallet_id'] as int,
      categoryId: map['category_id'] as int?,
      type: map['type'] as String,
      amount: (map['amount'] as num).toDouble(),
      date: DateTime.parse(map['date'] as String),
      note: map['note'] as String?,
      destinationWalletId: map['destination_wallet_id'] as int?,
      walletName: map['wallet_name'] as String?,
      destinationWalletName: map['dest_wallet_name'] as String?,
      categoryName: map['category_name'] as String?,
      categoryIcon: map['category_icon'] as String?,
      categoryColor: map['category_color'] as int?,
    );
  }
}
