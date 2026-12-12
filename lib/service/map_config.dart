import 'package:latlong2/latlong.dart';

/// Configurações centrais do mapa.
class MapConfig {
  MapConfig._();

  // O OpenStreetMap exige que o app se identifique.
  static const String userAgentPackage = 'com.example.carona';

  // Servidor de tiles. O servidor público do OSM é só para uso leve/testes;
  // em produção use um provedor próprio (MapTiler, Stadia, Mapbox, etc.).
  static const String tileUrl = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';

  // Centro usado quando ainda não há localização (Brasília).
  static const LatLng defaultCenter = LatLng(-15.7801, -47.9292);
  static const double defaultZoom = 15;
}