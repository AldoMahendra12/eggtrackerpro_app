class Cage {
  final int? id;
  final int farmId;
  final String name;
  final String birdType;
  final String? breed;
  final int totalBirds; // Current birds
  final int initialBirds; // Starting birds
  final int ageInWeeks;
  final DateTime startProductionDate;
  final String status; // 'Active', 'Inactive', etc.
  final int dailyFeedTargetGrams;

  Cage({
    this.id,
    required this.farmId,
    required this.name,
    required this.birdType,
    this.breed,
    required this.totalBirds,
    required this.initialBirds,
    required this.ageInWeeks,
    required this.startProductionDate,
    required this.status,
    this.dailyFeedTargetGrams = 120,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'farm_id': farmId,
      'name': name,
      'bird_type': birdType,
      'breed': breed,
      'total_birds': totalBirds,
      'initial_birds': initialBirds,
      'age_in_weeks': ageInWeeks,
      'start_production_date': startProductionDate.toIso8601String(),
      'status': status,
      'daily_feed_target_grams': dailyFeedTargetGrams,
    };
  }

  factory Cage.fromMap(Map<String, dynamic> map) {
    return Cage(
      id: map['id'],
      farmId: map['farm_id'],
      name: map['name'],
      birdType: map['bird_type'],
      breed: map['breed'],
      totalBirds: map['total_birds'],
      initialBirds: map['initial_birds'] ?? map['total_birds'],
      ageInWeeks: map['age_in_weeks'] ?? 0,
      startProductionDate: DateTime.parse(map['start_production_date']),
      status: map['status'] ?? 'Active',
      dailyFeedTargetGrams: map['daily_feed_target_grams'] ?? 120,
    );
  }
}
