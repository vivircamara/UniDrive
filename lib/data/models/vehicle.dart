// Veículo cadastrado por um motorista 
class Vehicle {
  const Vehicle({
    this.id,
    required this.userId,
    required this.type,
    required this.plate,
    required this.brand,
    required this.model,
    required this.color,
    required this.year,
    required this.capacity,
    required this.consumption,
  });

  final String? id;
  final String userId;
  final String type;
  final String plate;
  final String brand;
  final String model;
  final String color;
  final int year;
  final int capacity;
  final double consumption;

  factory Vehicle.fromMap(Map<String, dynamic> map) {
    return Vehicle(
      id: map['id'] as String?,
      userId: map['user_id'] as String,
      type: map['type'] as String,
      plate: map['plate'] as String,
      brand: map['brand'] as String,
      model: (map['model'] as String?) ?? '',
      color: map['color'] as String,
      year: (map['year'] as num).toInt(),
      capacity: (map['capacity'] as num).toInt(),
      consumption: (map['consumption'] as num).toDouble(),
    );
  }

  Map<String, dynamic> toMap() => {
        'user_id': userId,
        'type': type,
        'plate': plate.toUpperCase().trim(),
        'brand': brand,
        'model': model.trim(),
        'color': color,
        'year': year,
        'capacity': capacity,
        'consumption': consumption,
      };
}
