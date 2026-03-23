class Farm {
  final int? id;
  final String name;
  final String? location;
  final String? address;
  final String? animalType; // e.g., 'Chicken', 'Duck'
  final List<String>? eggGrades;
  final String? logoUrl;
  final String? ownerName;
  final DateTime createdDate;

  Farm({
    this.id,
    required this.name,
    this.location,
    this.address,
    this.animalType,
    this.eggGrades,
    this.logoUrl,
    this.ownerName,
    required this.createdDate,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'location': location,
      'address': address,
      'animal_type': animalType,
      'egg_grades': eggGrades,
      'logo_url': logoUrl,
      'owner_name': ownerName,
      'created_date': createdDate.toIso8601String(),
    };
  }

  factory Farm.fromMap(Map<String, dynamic> map) {
    return Farm(
      id: map['id'],
      name: map['name'],
      location: map['location'],
      address: map['address'],
      animalType: map['animal_type'],
      eggGrades: map['egg_grades'] != null ? List<String>.from(map['egg_grades']) : null,
      logoUrl: map['logo_url'],
      ownerName: map['owner_name'],
      createdDate: DateTime.parse(map['created_date']),
    );
  }

  Farm copyWith({
    int? id,
    String? name,
    String? location,
    String? address,
    String? animalType,
    List<String>? eggGrades,
    String? logoUrl,
    String? ownerName,
    DateTime? createdDate,
  }) {
    return Farm(
      id: id ?? this.id,
      name: name ?? this.name,
      location: location ?? this.location,
      address: address ?? this.address,
      animalType: animalType ?? this.animalType,
      eggGrades: eggGrades ?? this.eggGrades,
      logoUrl: logoUrl ?? this.logoUrl,
      ownerName: ownerName ?? this.ownerName,
      createdDate: createdDate ?? this.createdDate,
    );
  }
}
