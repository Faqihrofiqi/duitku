class DebtPayment {
  final int? id;
  final int debtId;
  final int walletId;
  final double amount;
  final DateTime paymentDate;
  final String? note;

  // Joined presentation fields
  final String? walletName;

  DebtPayment({
    this.id,
    required this.debtId,
    required this.walletId,
    required this.amount,
    required this.paymentDate,
    this.note,
    this.walletName,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'debt_id': debtId,
      'wallet_id': walletId,
      'amount': amount,
      'payment_date': paymentDate.toIso8601String(),
      'note': note,
    };
  }

  factory DebtPayment.fromMap(Map<String, dynamic> map) {
    return DebtPayment(
      id: map['id'] as int?,
      debtId: map['debt_id'] as int,
      walletId: map['wallet_id'] as int,
      amount: (map['amount'] as num).toDouble(),
      paymentDate: DateTime.parse(map['payment_date'] as String),
      note: map['note'] as String?,
      walletName: map['wallet_name'] as String?,
    );
  }
}
