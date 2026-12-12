import 'package:latlong2/latlong.dart';

import '../core/calculos/calculo_carona.dart';

class PlaceItem {
  const PlaceItem({
    required this.name,
    required this.address,
    this.distance,
    this.lat,
    this.lng,
  });

  final String name; 
  final String address; 
  final String? distance; 
  final double? lat; 
  final double? lng; 

  // Coordenadas do local, se conhecidas
  LatLng? get latLng => (lat != null && lng != null) ? LatLng(lat!, lng!) : null;

}

// Sugestão de preço calculada para a viagem.
class PriceSuggestion {
  const PriceSuggestion({
    required this.consumption,
    required this.fuelPrice,
    required this.price,
    this.vehicleImage,
  });

  final String consumption; 
  final String fuelPrice; 
  final double price; 
  final String? vehicleImage; // manter desativado por enquanto

 
}

// Resultado confirmado na tela de sugestão de preço e devolvido ao formulário de Oferecer Carona. Só existe depois de o motor ter calculado a viagem.
class SugestaoCaronaSelecionada {
  const SugestaoCaronaSelecionada({
    required this.resultado,
    required this.precoPorPassageiro,
    required this.ocupantes,
  });

  final ResultadoCalculoCarona resultado;
  final double precoPorPassageiro;
  final int ocupantes;
}

// Dados  do motorista e do veículo de uma oferta,
class DriverDetails {
  const DriverDetails({
    this.driverName = 'Motorista UniDrive',
    this.vehicleType = 'Carro',
    this.brand = 'Não informado',
    this.color = 'Não informado',
    this.year = 0,
    this.plate = 'Não informado',
  });

  final String driverName;
  final String vehicleType;
  final String brand;
  final String color;
  final int year;
  final String plate;

  String get yearLabel => year > 0 ? '$year' : 'Não informado';

  factory DriverDetails.fromJson(Map<String, dynamic> json) {
    return DriverDetails(
      driverName: (json['driverName'] as String?) ?? 'Motorista UniDrive',
      vehicleType: (json['vehicleType'] as String?) ?? 'Carro',
      brand: (json['brand'] as String?) ?? 'Não informado',
      color: (json['color'] as String?) ?? 'Não informado',
      year: (json['year'] as num?)?.toInt() ?? 0,
      plate: (json['plate'] as String?) ?? 'Não informado',
    );
  }
}

// Dados da carona marcada
class RideDetails {
  const RideDetails({
    required this.departureLabel,
    required this.driverName,
    required this.meetingPoint,
    required this.rating,
    required this.reviews,
    required this.price,
    this.driverPhoto,
    this.carImage,
  });

  final String departureLabel; 
  final String driverName;
  final String meetingPoint; 
  final double rating;
  final int reviews;
  final String price;
  final String? driverPhoto; //desativado
  final String? carImage; // desativado


}

// Formata um valor em reais
String formatBRL(double value) =>
    'R\$ ${value.toStringAsFixed(2).replaceAll('.', ',')}';