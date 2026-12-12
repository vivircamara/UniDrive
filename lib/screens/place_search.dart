import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:latlong2/latlong.dart';

import '../components/app_overlay.dart';
import '../components/map_overlay.dart';
import '../components/place_list_item.dart';
import '../models/ride_models.dart';
import '../service/geocoding_service.dart';
import '../service/location_service.dart';
import '../theme/app_colors.dart';

/// Busca de local: o usuário digita o endereço (ou usa o GPS) 
class PlaceSearch extends StatefulWidget {
  const PlaceSearch({
    super.key,
    required this.title,
    this.near,
    this.showCurrentLocation = false,
  });

  final String title;

  // Ponto de referência: favorece resultados próximos e mostra distâncias.
  final LatLng? near;

  // a opção "Usar minha localização atual" 
  final bool showCurrentLocation;

  static Future<PlaceItem?> open(
    BuildContext context, {
    required String title,
    LatLng? near,
    bool showCurrentLocation = false,
  }) {
    return Navigator.of(context).push<PlaceItem>(
      MaterialPageRoute(
        builder: (_) => PlaceSearch(
          title: title,
          near: near,
          showCurrentLocation: showCurrentLocation,
        ),
      ),
    );
  }

  @override
  State<PlaceSearch> createState() => _PlaceSearchState();
}

class _PlaceSearchState extends State<PlaceSearch> {
  final _controller = TextEditingController();
  Timer? _debounce;

  List<PlaceItem> _results = [];
  bool _searching = false;
  bool _locating = false;
  String? _message;

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String text) {
    _debounce?.cancel();
    final query = text.trim();

    if (query.length < 3) {
      setState(() {
        _results = [];
        _message = null;
        _searching = false;
      });
      return;
    }

    setState(() => _searching = true);
    // Espera o usuário parar de digitar (o Nominatim limita 1 req/s).
    _debounce = Timer(const Duration(milliseconds: 900), () => _search(query));
  }

  Future<void> _search(String query) async {
    try {
      final results = await GeocodingService.search(query, near: widget.near);
      if (!mounted || _controller.text.trim() != query) return;
      setState(() {
        _results = results;
        _message = results.isEmpty ? 'Nenhum resultado encontrado.' : null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _results = [];
        _message = 'Não foi possível buscar. Verifique a conexão.';
      });
    } finally {
      if (mounted && _controller.text.trim() == query) {
        setState(() => _searching = false);
      }
    }
  }

  Future<void> _useCurrentLocation() async {
    setState(() => _locating = true);
    try {
      final point = await LocationService.getCurrentLatLng();
      final place = await GeocodingService.reverse(point);
      if (!mounted) return;
      Navigator.of(context).pop(place);
    } on LocationException catch (e) {
      _showMessage(e.message);
    } catch (_) {
      _showMessage('Não foi possível obter sua localização.');
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  void _showMessage(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: AppColors.border),
    );

    return MapOverlay(
      center: widget.near,
      overlay: AppOverlay(
        title: widget.title,
        titleWeight: FontWeight.w500,
        contentPadding: EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: TextField(
                controller: _controller,
                autofocus: true,
                textInputAction: TextInputAction.search,
                onChanged: _onChanged,
                onSubmitted: (v) {
                  final query = v.trim();
                  if (query.length < 3) return;
                  _debounce?.cancel();
                  setState(() => _searching = true);
                  _search(query);
                },
                style: GoogleFonts.montserrat(
                  fontSize: 16,
                  color: AppColors.text,
                ),
                decoration: InputDecoration(
                  hintText: 'Digite o endereço ou local',
                  hintStyle: GoogleFonts.montserrat(
                    fontSize: 16,
                    color: AppColors.subtitle,
                  ),
                  prefixIcon: const Icon(
                    Icons.search,
                    color: AppColors.colorPrimary,
                  ),
                  contentPadding: const EdgeInsets.symmetric(vertical: 18),
                  enabledBorder: border,
                  focusedBorder: border.copyWith(
                    borderSide: const BorderSide(color: AppColors.colorPrimary),
                  ),
                ),
              ),
            ),
            if (widget.showCurrentLocation)
              InkWell(
                onTap: _locating ? null : _useCurrentLocation,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.my_location,
                          color: AppColors.colorPrimary),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Usar minha localização atual',
                          style: GoogleFonts.montserrat(
                            fontSize: 15,
                            fontWeight: FontWeight.w500,
                            color: AppColors.text,
                          ),
                        ),
                      ),
                      if (_locating)
                        const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                    ],
                  ),
                ),
              ),
            if (_searching)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_message != null)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  _message!,
                  style: GoogleFonts.montserrat(
                    fontSize: 13,
                    color: AppColors.subtitle,
                  ),
                ),
              )
            else
              for (final place in _results)
                PlaceListItem(
                  place: place,
                  onTap: () => Navigator.of(context).pop(place),
                ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }
}