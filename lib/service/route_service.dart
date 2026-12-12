import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

// Calcula a rota de carro entre dois pontos usando o OSRM.

// o servidor público (router.project-osrm.org) é uma demonstração,sem garantia de disponibilidade
class RouteService {
  RouteService._();

  // Retorna os pontos da rota
  static Future<List<LatLng>> route(LatLng from, LatLng to) async {
    final data = await _request(from, to, overview: 'full', geometries: 'geojson');
    final routes = data['routes'] as List?;
    if (routes == null || routes.isEmpty) {
      throw Exception('Nenhuma rota encontrada');
    }

    final coords = routes.first['geometry']['coordinates'] as List;
    // GeoJSON vem como [longitude, latitude].
    return coords
        .map((c) => LatLng((c[1] as num).toDouble(), (c[0] as num).toDouble()))
        .toList();
  }

  // Distância real da viagem, em quilômetros, conforme a malha viária. aLimenta a calculadora
 
  static Future<double> distanceKm(LatLng from, LatLng to) async {
    final data = await _request(from, to, overview: 'false');

    final routes = data['routes'] as List?;
    if (routes == null || routes.isEmpty) {
      throw Exception('Nenhuma rota encontrada');
    }

    final meters = (routes.first['distance'] as num?)?.toDouble();
    if (meters == null) {
      throw Exception('O provedor de rotas não informou a distância');
    }
    return meters / 1000;
  }

  static Future<Map<String, dynamic>> _request(
    LatLng from,
    LatLng to, {
    required String overview,
    String? geometries,
  }) async {
    final params = <String, String>{
      'overview': overview,
      'geometries': ?geometries,
    };
    final uri = Uri.parse(
      'https://router.project-osrm.org/route/v1/driving/'
      '${from.longitude},${from.latitude};${to.longitude},${to.latitude}',
    ).replace(queryParameters: params);

    final response = await http.get(uri);
    if (response.statusCode != 200) {
      throw Exception('Falha ao calcular a rota (${response.statusCode})');
    }
    return jsonDecode(response.body) as Map<String, dynamic>;
  }
}