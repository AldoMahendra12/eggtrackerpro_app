class FeedStock {
  final double currentStockKg;
  final DateTime? lastDecayTimestamp;

  FeedStock({
    required this.currentStockKg,
    this.lastDecayTimestamp,
  });

  Map<String, dynamic> toMap() {
    return {
      'current_stock_kg': currentStockKg,
      'last_decay_timestamp': lastDecayTimestamp?.toIso8601String(),
    };
  }

  factory FeedStock.fromMap(Map<String, dynamic> map) {
    return FeedStock(
      currentStockKg: (map['current_stock_kg'] as num?)?.toDouble() ?? 0.0,
      lastDecayTimestamp: map['last_decay_timestamp'] != null
          ? DateTime.parse(map['last_decay_timestamp'])
          : null,
    );
  }
}

class FeedAlertStatus {
  final double daysRemaining;
  final bool isLowStock;

  FeedAlertStatus({
    required this.daysRemaining,
    required this.isLowStock,
  });
}
