class Wallet {
  final int? id;
  final String name;
  final String type; // 'cash', 'bank', 'ewallet', 'other'
  final double initialBalance;
  final double currentBalance;
  final String icon;
  final int color;

  Wallet({
    this.id,
    required this.name,
    required this.type,
    required this.initialBalance,
    required this.currentBalance,
    this.icon = 'account_balance_wallet',
    this.color = 0xFF3B82F6,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'type': type,
      'initial_balance': initialBalance,
      'current_balance': currentBalance,
      'icon': icon,
      'color': color,
    };
  }

  factory Wallet.fromMap(Map<String, dynamic> map) {
    return Wallet(
      id: map['id'] as int?,
      name: map['name'] as String,
      type: map['type'] as String,
      initialBalance: (map['initial_balance'] as num).toDouble(),
      currentBalance: (map['current_balance'] as num).toDouble(),
      icon: map['icon'] as String? ?? 'account_balance_wallet',
      color: map['color'] as int? ?? 0xFF3B82F6,
    );
  }

  Wallet copyWith({
    int? id,
    String? name,
    String? type,
    double? initialBalance,
    double? currentBalance,
    String? icon,
    int? color,
  }) {
    return Wallet(
      id: id ?? this.id,
      name: name ?? this.name,
      type: type ?? this.type,
      initialBalance: initialBalance ?? this.initialBalance,
      currentBalance: currentBalance ?? this.currentBalance,
      icon: icon ?? this.icon,
      color: color ?? this.color,
    );
  }
}
