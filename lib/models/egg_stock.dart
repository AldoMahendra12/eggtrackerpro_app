class EggStock {
  final int totalEggs;
  final int lowStockThreshold;
  final DateTime? updatedAt;

  EggStock({
    required this.totalEggs,
    this.lowStockThreshold = 100,
    this.updatedAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'total_eggs': totalEggs,
      'low_stock_threshold': lowStockThreshold,
      'updated_at': updatedAt?.toIso8601String(),
    };
  }

  factory EggStock.fromMap(Map<String, dynamic> map) {
    return EggStock(
      totalEggs: map['total_eggs'] ?? 0,
      lowStockThreshold: map['low_stock_threshold'] ?? 100,
      updatedAt: map['updated_at'] != null ? DateTime.parse(map['updated_at']) : null,
    );
  }

  EggStock copyWith({
    int? totalEggs,
    int? lowStockThreshold,
    DateTime? updatedAt,
  }) {
    return EggStock(
      totalEggs: totalEggs ?? this.totalEggs,
      lowStockThreshold: lowStockThreshold ?? this.lowStockThreshold,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
