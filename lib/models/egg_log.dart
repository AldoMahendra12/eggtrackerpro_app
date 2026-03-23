import 'package:intl/intl.dart';

class EggLog {
  final int? id;
  final DateTime date;
  final int farmId;
  final int cageId;
  final int totalEggs;
  final int brokenEggs;
  final int mortalityCount;
  final int cullCount;
  final Map<String, double>? grades; // grade key -> value (count or weight)
  final Map<String, double>? gradePrices; // grade key -> price at time of entry
  final double? feedKg;
  final double? eggWeightKg;
  final double? eggPrice; // Historical price at the time of entry (legacy)
  final String? notes;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  EggLog({
    this.id,
    required this.date,
    required this.farmId,
    required this.cageId,
    required this.totalEggs,
    this.brokenEggs = 0,
    this.mortalityCount = 0,
    this.cullCount = 0,
    this.grades,
    this.gradePrices,
    this.feedKg,
    this.eggWeightKg,
    this.eggPrice,
    this.notes,
    this.createdAt,
    this.updatedAt,
  });

  // Calculated Fields
  int get goodEggs => totalEggs - brokenEggs;

  double getProductionRate(int birdCount) {
    if (birdCount <= 0) return 0.0;
    return (totalEggs / birdCount) * 100;
  }

  double calculateFCR(String birdType) {
    if (feedKg == null || feedKg! <= 0 || totalEggs <= 0) return 0.0;
    double weight = eggWeightKg ?? 0.0;
    if (weight <= 0) {
      // Prediction logic
      double avgWeight = birdType.toLowerCase().contains('duck') ? 0.07 : 0.062;
      weight = totalEggs * avgWeight;
    }
    return feedKg! / weight;
  }

  double getEggsPerBird(int birdCount) {
    if (birdCount <= 0) return 0.0;
    return totalEggs / birdCount;
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'date': DateFormat('yyyy-MM-dd').format(date),
      'farm_id': farmId,
      'cage_id': cageId,
      'total_eggs': totalEggs,
      'broken_eggs': brokenEggs,
      'mortality_count': mortalityCount,
      'cull_count': cullCount,
      'grades': grades,
      'grade_prices': gradePrices,
      'feed_kg': feedKg,
      'egg_weight_kg': eggWeightKg,
      'egg_price': eggPrice,
      'notes': notes,
      'created_at': createdAt?.toIso8601String(),
      'updated_at': updatedAt?.toIso8601String(),
    };
  }

  factory EggLog.fromMap(Map<String, dynamic> map) {
    return EggLog(
      id: map['id'],
      date: DateTime.parse(map['date']),
      farmId: map['farm_id'],
      cageId: map['cage_id'],
      totalEggs: map['total_eggs'],
      brokenEggs: map['broken_eggs'] ?? 0,
      mortalityCount: map['mortality_count'] ?? 0,
      cullCount: map['cull_count'] ?? 0,
      grades: map['grades'] != null
          ? Map<String, double>.from(
              map['grades'].map((k, v) => MapEntry(k, (v as num).toDouble())))
          : null,
      gradePrices: map['grade_prices'] != null
          ? Map<String, double>.from(map['grade_prices']
              .map((k, v) => MapEntry(k, (v as num).toDouble())))
          : null,
      feedKg: (map['feed_kg'] as num?)?.toDouble(),
      eggWeightKg: (map['egg_weight_kg'] as num?)?.toDouble(),
      eggPrice: (map['egg_price'] as num?)?.toDouble(),
      notes: map['notes'],
      createdAt:
          map['created_at'] != null ? DateTime.parse(map['created_at']) : null,
      updatedAt:
          map['updated_at'] != null ? DateTime.parse(map['updated_at']) : null,
    );
  }
}
