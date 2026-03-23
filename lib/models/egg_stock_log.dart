import 'package:cloud_firestore/cloud_firestore.dart';

class EggStockLog {
  final String? id;
  final String type; // 'IN', 'OUT'
  final int amount;
  final String reason;
  final DateTime timestamp;
  final Map<String, dynamic>? metadata;

  EggStockLog({
    this.id,
    required this.type,
    required this.amount,
    required this.reason,
    required this.timestamp,
    this.metadata,
  });

  Map<String, dynamic> toMap() {
    return {
      'type': type,
      'amount': amount,
      'reason': reason,
      'timestamp': Timestamp.fromDate(timestamp),
      'metadata': metadata,
    };
  }

  factory EggStockLog.fromMap(Map<String, dynamic> map, String id) {
    return EggStockLog(
      id: id,
      type: map['type'] ?? 'IN',
      amount: map['amount'] ?? 0,
      reason: map['reason'] ?? 'Manual Adjustment',
      timestamp: (map['timestamp'] as Timestamp).toDate(),
      metadata: map['metadata'],
    );
  }
}
