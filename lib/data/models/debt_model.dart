class Debt {
  final int? id;
  final String personName;
  final String type; // 'debt' (kita berhutang ke orang), 'receivable' (orang berhutang ke kita / piutang)
  final double totalAmount;
  final double paidAmount;
  final DateTime dueDate;
  final String status; // 'unpaid', 'partially_paid', 'paid'
  final String? note;

  Debt({
    this.id,
    required this.personName,
    required this.type,
    required this.totalAmount,
    this.paidAmount = 0.0,
    required this.dueDate,
    this.status = 'unpaid',
    this.note,
  });

  double get remainingAmount => (totalAmount - paidAmount).clamp(0.0, double.infinity);
  bool get isPaid => status == 'paid' || paidAmount >= totalAmount;
  bool get isOverdue => DateTime.now().isAfter(dueDate) && !isPaid;

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'person_name': personName,
      'type': type,
      'total_amount': totalAmount,
      'paid_amount': paidAmount,
      'due_date': dueDate.toIso8601String(),
      'status': status,
      'note': note,
    };
  }

  factory Debt.fromMap(Map<String, dynamic> map) {
    return Debt(
      id: map['id'] as int?,
      personName: map['person_name'] as String,
      type: map['type'] as String,
      totalAmount: (map['total_amount'] as num).toDouble(),
      paidAmount: (map['paid_amount'] as num?)?.toDouble() ?? 0.0,
      dueDate: DateTime.parse(map['due_date'] as String),
      status: map['status'] as String? ?? 'unpaid',
      note: map['note'] as String?,
    );
  }

  Debt copyWith({
    int? id,
    String? personName,
    String? type,
    double? totalAmount,
    double? paidAmount,
    DateTime? dueDate,
    String? status,
    String? note,
  }) {
    return Debt(
      id: id ?? this.id,
      personName: personName ?? this.personName,
      type: type ?? this.type,
      totalAmount: totalAmount ?? this.totalAmount,
      paidAmount: paidAmount ?? this.paidAmount,
      dueDate: dueDate ?? this.dueDate,
      status: status ?? this.status,
      note: note ?? this.note,
    );
  }
}
