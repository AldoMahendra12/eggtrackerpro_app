class Buyer {
  final String id;
  final String name;
  final String? phone;
  final String? address;
  final String? notes;
  final DateTime createdAt;

  Buyer({
    required this.id,
    required this.name,
    this.phone,
    this.address,
    this.notes,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'phone': phone,
        'address': address,
        'notes': notes,
        'created_at': createdAt.toIso8601String(),
      };

  factory Buyer.fromMap(Map<String, dynamic> map) => Buyer(
        id: map['id'],
        name: map['name'],
        phone: map['phone'],
        address: map['address'],
        notes: map['notes'],
        createdAt: DateTime.parse(map['created_at']),
      );

  Buyer copyWith({
    String? name,
    String? phone,
    String? address,
    String? notes,
  }) =>
      Buyer(
        id: id,
        createdAt: createdAt,
        name: name ?? this.name,
        phone: phone ?? this.phone,
        address: address ?? this.address,
        notes: notes ?? this.notes,
      );
}
