import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

// Erro  ao obter a localização do aparelho.
class LocationException implements Exception {
  const LocationException(this.message);
  final String message;

  @override
  String toString() => message;
}

// Acesso GPS do aparelho.
class LocationService {
  LocationService._();

  // Pede permissão (se preciso) e retorna a posição atual.
  static Future<LatLng> getCurrentLatLng() async {
    final enabled = await Geolocator.isLocationServiceEnabled();
    if (!enabled) {
      throw const LocationException('O GPS está desligado. Ative a localização.');
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied) {
      throw const LocationException('Permissão de localização negada.');
    }
    if (permission == LocationPermission.deniedForever) {
      throw const LocationException(
        'Permissão de localização bloqueada. Ative nas configurações do aparelho.',
      );
    }

    final position = await Geolocator.getCurrentPosition();
    return LatLng(position.latitude, position.longitude);
  }
}