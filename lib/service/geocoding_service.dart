import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import '../models/ride_models.dart';
import 'map_config.dart';

// Busca de endereços (texto -> coordenadas) e geocodificação revers (coordenadas -> endereço) usando OpenStreetMap
//  o servidor público do Nominatim tem política de uso: no máx1 requisição por segundo, sem autocompletar a cada tecla e com

class GeocodingService {
  GeocodingService._();

  static const _base = 'https://nominatim.openstreetmap.org';
  static const _headers = {
    'User-Agent': MapConfig.userAgentPackage,
    'Accept-Language': 'pt-BR',
  };
  static const _distance = Distance(roundResult: false);

  // Busca locais pelo texto digitado. Se near for informado, favorece resultados próximos e calcula a distância de cada um.
  static Future<List<PlaceItem>> search(String query, {LatLng? near}) async {
    final params = <String, String>{
      'q': query,
      'format': 'jsonv2',
      'limit': '8',
      'countrycodes': 'br',
      if (near != null)
        'viewbox': '${near.longitude - 0.4},${near.latitude + 0.4},'
            '${near.longitude + 0.4},${near.latitude - 0.4}',
    };
    final uri = Uri.parse('$_base/search').replace(queryParameters: params);

    final response = await http.get(uri, headers: _headers);
    if (response.statusCode != 200) {
      throw Exception('Falha na busca (${response.statusCode})');
    }

    final list = jsonDecode(response.body) as List;
    return list
        .map((e) => _fromJson(e as Map<String, dynamic>, near: near))
        .toList();
  }

  // Converte coordenadas em um endereço legível.
  static Future<PlaceItem> reverse(
    LatLng point, {
    String name = 'Local Atual',
  }) async {
    final uri = Uri.parse('$_base/reverse').replace(queryParameters: {
      'lat': '${point.latitude}',
      'lon': '${point.longitude}',
      'format': 'jsonv2',
    });

    final response = await http.get(uri, headers: _headers);
    String address = 'Localização atual';
    if (response.statusCode == 200) {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      address = (data['display_name'] as String?) ?? address;
    }

    return PlaceItem(
      name: name,
      address: address,
      lat: point.latitude,
      lng: point.longitude,
    );
  }

  static PlaceItem _fromJson(Map<String, dynamic> e, {LatLng? near}) {
    final lat = double.parse(e['lat'].toString());
    final lng = double.parse(e['lon'].toString());
    final display = (e['display_name'] as String?) ?? '';

    final rawName = (e['name'] as String?)?.trim() ?? '';
    final name = rawName.isNotEmpty ? rawName : display.split(',').first.trim();

    String? distance;
    if (near != null) {
      final km = _distance.as(LengthUnit.Kilometer, near, LatLng(lat, lng));
      distance = '${km.toStringAsFixed(1)}km';
    }

    return PlaceItem(
      name: name,
      address: display,
      distance: distance,
      lat: lat,
      lng: lng,
    );
  }
}