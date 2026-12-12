import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../components/button/wide_button.dart';
import '../components/inputs/input_number.dart';
import '../components/inputs/input_search_where.dart';
import '../components/place_list_item.dart';
import '../data/models/ride.dart';
import '../data/repositories/ride_repository.dart';
import '../models/ride_models.dart';
import '../service/geocoding_service.dart';
import '../service/location_service.dart';
import '../theme/app_colors.dart';
import 'place_search.dart';
import 'ride_details.dart';
import 'solicitar_nova_carona.dart';


// A origem começa com a localização do aparelho; ao escolher o destino, busca no banco as ofertas cuja origem OU destino se pareçam com eles.
class SelectEndereco extends StatefulWidget {
  const SelectEndereco({super.key});

  @override
  State<SelectEndereco> createState() => _SelectEnderecoState();
}

class _SelectEnderecoState extends State<SelectEndereco> {
  final _rides = const RideRepository();

  PlaceItem? _origin;
  PlaceItem? _destination;
  int _passengers = 1;
  List<Ride> _availableRides = [];
  bool _loadingRoutes = false;

  @override
  void initState() {
    super.initState();
    _loadCurrentLocation();
  }

  /// Usa o GPS como origem inicial. Se falhar, o usuário digita o local.
  Future<void> _loadCurrentLocation() async {
    try {
      final point = await LocationService.getCurrentLatLng();
      final place = await GeocodingService.reverse(point);
      if (!mounted) return;
      setState(() => _origin = place);
    } on LocationException catch (e) {
      _showMessage(e.message);
    } catch (_) {
      // Sem conexão: o usuário pode digitar a origem.
    }
  }

  Future<void> _pickPlace({required bool isOrigin}) async {
    final place = await PlaceSearch.open(
      context,
      title: isOrigin ? 'De onde?' : 'Para onde?',
      near: isOrigin ? null : _origin?.latLng,
      showCurrentLocation: isOrigin,
    );
    if (place == null || !mounted) return;

    setState(() {
      if (isOrigin) {
        _origin = place;
      } else {
        _destination = place;
      }
    });
    if (!isOrigin || _destination != null) _loadMatchingRoutes();
  }

  Future<void> _loadMatchingRoutes() async {
    final origin = _origin;
    final destination = _destination;
    if (origin == null || destination == null) return;

    setState(() {
      _loadingRoutes = true;
      _availableRides = [];
    });
    try {
      final rides = await _rides.searchAvailableMatches(
        origin.name,
        destination.name,
      );
      if (!mounted) return;
      setState(() => _availableRides = rides);
    } catch (_) {
      if (mounted) _showMessage('Não foi possível carregar as rotas disponíveis.');
    } finally {
      if (mounted) setState(() => _loadingRoutes = false);
    }
  }

  void _openDetails(Ride ride) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => RideDetailsScreen(
          ride: ride,
          passengers: _passengers,
        ),
      ),
    );
  }

  void _requestNewRide() {
    final origin = _origin;
    final destination = _destination;
    if (origin == null || destination == null) return;

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SolicitarNovaCarona(
          origin: origin,
          destination: destination,
          passengers: _passengers,
        ),
      ),
    );
  }

  void _showMessage(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    final titleStyle = GoogleFonts.montserrat(
      fontSize: 16,
      fontWeight: FontWeight.w500,
      color: AppColors.text,
    );

    return Scaffold(
      backgroundColor: AppColors.colorWhite,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Selecionar Endereço',
                    style: GoogleFonts.montserrat(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: AppColors.colorSecondary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  InputSearchWhere.tile(
                    icon: Icons.my_location,
                    hint: _origin?.name ?? 'De onde?',
                    onTap: () => _pickPlace(isOrigin: true),
                  ),
                  const SizedBox(height: 16),
                  InputSearchWhere.tile(
                    icon: Icons.location_on,
                    hint: _destination?.name ?? 'Para onde?',
                    onTap: () => _pickPlace(isOrigin: false),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Text('Passageiros', style: titleStyle),
                      const SizedBox(width: 12),
                      InputNumber(
                        value: _passengers,
                        onChanged: (v) => setState(() => _passengers = v),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            const Divider(height: 1, thickness: 1, color: AppColors.border),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 14, 16, 6),
              child: Text('Rotas Disponíveis', style: titleStyle),
            ),
            Expanded(
              child: _buildRoutes(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRoutes() {
    if (_destination == null) {
      return const Padding(
        padding: EdgeInsets.fromLTRB(22, 12, 16, 16),
        child: Text(
          'Escolha o destino para ver as rotas disponíveis.',
          style: TextStyle(fontSize: 14, color: AppColors.subtitle),
        ),
      );
    }

    if (_loadingRoutes) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_availableRides.isEmpty) {
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(22, 12, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Não há caronas diponives para esse destino. '
              'Registre sua solicitação de carona',
              style: TextStyle(fontSize: 14, color: AppColors.subtitle),
            ),
            const SizedBox(height: 20),
            _actionButtons(),
          ],
        ),
      );
    }

   
    return Column(
      children: [
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(vertical: 8),
            itemCount: _availableRides.length,
            itemBuilder: (context, index) {
              final ride = _availableRides[index];
              final departure = ride.departsAt == null
                  ? 'a combinar'
                  : '${ride.departsAt!.hour.toString().padLeft(2, '0')}h';
              return PlaceListItem(
                place: PlaceItem(
                  name: '${ride.origin} → ${ride.destination}',
                  address: '${formatBRL(ride.price)}  ·  '
                      '${ride.seats} vaga(s)  ·  $departure',
                  distance: departure,
                  lat: ride.originLat,
                  lng: ride.originLng,
                ),
                onTap: () => _openDetails(ride),
              );
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: _actionButtons(),
        ),
      ],
    );
  }

  // Botões de ação exibidos tanto com quanto sem rotas compatíveis.
  Widget _actionButtons() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        WideButton(
          label: 'Solicitar Nova Carona',
          color: AppColors.colorPrimary,
          centered: true,
          fontSize: 16,
          fontWeight: FontWeight.w600,
          onPressed: _requestNewRide,
        ),
        const SizedBox(height: 12),
        WideButton(
          label: 'Cancelar',
          color: AppColors.colorRed,
          centered: true,
          fontSize: 16,
          fontWeight: FontWeight.w600,
          onPressed: _cancel,
        ),
      ],
    );
  }

  // Cancela o fluxo e volta para a home.
  void _cancel() {
    Navigator.of(context).pushNamedAndRemoveUntil('/home', (_) => false);
  }
}
