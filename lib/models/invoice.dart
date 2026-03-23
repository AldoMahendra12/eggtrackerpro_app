enum InvoiceStatus { unpaid, paid, overdue }

class InvoiceItem {
  final String description; // e.g. "Telur Grade A"
  final double quantity;    // count in butir or weight in kg
  final String unit;        // 'butir' or 'kg'
  final double pricePerUnit;

  InvoiceItem({
    required this.description,
    required this.quantity,
    required this.unit,
    required this.pricePerUnit,
  });

  double get subtotal => quantity * pricePerUnit;

  Map<String, dynamic> toMap() => {
        'description': description,
        'quantity': quantity,
        'unit': unit,
        'price_per_unit': pricePerUnit,
      };

  factory InvoiceItem.fromMap(Map<String, dynamic> map) => InvoiceItem(
        description: map['description'],
        quantity: (map['quantity'] as num).toDouble(),
        unit: map['unit'],
        pricePerUnit: (map['price_per_unit'] as num).toDouble(),
      );
}

class Invoice {
  final String id;
  final String invoiceNumber;   // e.g. "INV-2026-001"
  final String buyerId;
  final String buyerName;       // denormalized
  final String? buyerPhone;     // denormalized
  final String? buyerAddress;   // denormalized
  final String farmId;
  final String farmName;        // denormalized
  final List<InvoiceItem> items;
  final DateTime date;
  final DateTime dueDate;
  final InvoiceStatus status;
  final String? notes;
  final DateTime createdAt;

  Invoice({
    required this.id,
    required this.invoiceNumber,
    required this.buyerId,
    required this.buyerName,
    this.buyerPhone,
    this.buyerAddress,
    required this.farmId,
    required this.farmName,
    required this.items,
    required this.date,
    required this.dueDate,
    this.status = InvoiceStatus.unpaid,
    this.notes,
    required this.createdAt,
  });

  double get total => items.fold(0, (sum, i) => sum + i.subtotal);

  InvoiceStatus get effectiveStatus {
    if (status == InvoiceStatus.paid) return InvoiceStatus.paid;
    if (dueDate.isBefore(DateTime.now())) return InvoiceStatus.overdue;
    return InvoiceStatus.unpaid;
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'invoice_number': invoiceNumber,
        'buyer_id': buyerId,
        'buyer_name': buyerName,
        'buyer_phone': buyerPhone,
        'buyer_address': buyerAddress,
        'farm_id': farmId,
        'farm_name': farmName,
        'items': items.map((i) => i.toMap()).toList(),
        'date': date.toIso8601String(),
        'due_date': dueDate.toIso8601String(),
        'status': status.name,
        'notes': notes,
        'created_at': createdAt.toIso8601String(),
      };

  factory Invoice.fromMap(Map<String, dynamic> map) => Invoice(
        id: map['id'],
        invoiceNumber: map['invoice_number'],
        buyerId: map['buyer_id'],
        buyerName: map['buyer_name'],
        buyerPhone: map['buyer_phone'],
        buyerAddress: map['buyer_address'],
        farmId: map['farm_id'],
        farmName: map['farm_name'],
        items: (map['items'] as List)
            .map((i) => InvoiceItem.fromMap(i as Map<String, dynamic>))
            .toList(),
        date: DateTime.parse(map['date']),
        dueDate: DateTime.parse(map['due_date']),
        status: InvoiceStatus.values.firstWhere(
            (s) => s.name == map['status'],
            orElse: () => InvoiceStatus.unpaid),
        notes: map['notes'],
        createdAt: DateTime.parse(map['created_at']),
      );

  Invoice copyWith({InvoiceStatus? status, String? notes}) => Invoice(
        id: id,
        invoiceNumber: invoiceNumber,
        buyerId: buyerId,
        buyerName: buyerName,
        buyerPhone: buyerPhone,
        buyerAddress: buyerAddress,
        farmId: farmId,
        farmName: farmName,
        items: items,
        date: date,
        dueDate: dueDate,
        createdAt: createdAt,
        status: status ?? this.status,
        notes: notes ?? this.notes,
      );
}
