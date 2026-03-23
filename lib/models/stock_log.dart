import 'package:cloud_firestore/cloud_firestore.dart';

class StockLog {
  final String? id;
  final String type; // 'AUTO_DECAY', 'MANUAL_ADJ', 'ADDITION'
  final double amountKg;
  final DateTime timestamp;
  final String? notes;
  final bool? isAddition;
  final String? reason;
  final int? daysPassed;

  StockLog({
    this.id,
    required this.type,
    required this.amountKg,
    required this.timestamp,
    this.notes,
    this.isAddition,
    this.reason,
    this.daysPassed,
  });

  Map<String, dynamic> toMap() {
    return {
      'type': type,
      'amount_kg': amountKg,
      'timestamp': Timestamp.fromDate(timestamp),
      'notes': notes,
      'is_addition': isAddition,
      'reason': reason,
      'days_passed': daysPassed,
    };
  }

  factory StockLog.fromMap(Map<String, dynamic> map, String id) {
    return StockLog(
      id: id,
      type: map['type'] ?? 'MANUAL',
      amountKg: (map['amount_kg'] as num?)?.toDouble() ?? 0.0,
      timestamp: (map['timestamp'] as Timestamp).toDate(),
      notes: map['notes'],
      isAddition: map['is_addition'],
      reason: map['reason'],
      daysPassed: map['days_passed'],
    );
  }
}
