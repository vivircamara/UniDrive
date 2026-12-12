import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../components/inputs/input_search_where.dart';
import '../../components/trip_details.dart';
import '../../data/models/ride.dart';
import '../../data/repositories/ride_repository.dart';
import '../../theme/app_colors.dart';
import '../ride_details.dart';
import '../select_endereco.dart';


class SolicitarTab extends StatefulWidget {
  const SolicitarTab({super.key});

  @override
  State<SolicitarTab> createState() => _SolicitarTabState();
}

class _SolicitarTabState extends State<SolicitarTab> {
  final RideRepository _rides = const RideRepository();

  List<Ride> _ridesDisponiveis = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadTrips();
  }

  Future<void> _loadTrips() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final rides = await _rides.listAvailable();
      if (!mounted) return;
      setState(() => _ridesDisponiveis = rides);
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Não foi possível carregar as viagens.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  // Abre os detalhes da oferta para o passageiro solicitar a carona.
  void _onCheckTrip(Ride ride) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => RideDetailsScreen(
          ride: ride,
          mode: RideDetailsMode.offer,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _loadTrips,
      child: ListView(
        padding: const EdgeInsets.only(top: 8, bottom: 120),
        children: [
          InputSearchWhere(
            leading: const Icon(Icons.search, size: 28),
            hint: 'Para onde?',
            boldHint: true,
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const SelectEndereco()),
              );
            },
          ),
          const SizedBox(height: 24),
          Text(
            'Rotas Disponíveis',
            style: GoogleFonts.montserrat(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: AppColors.colorSecondary,
            ),
          ),
          const SizedBox(height: 12),
          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 32),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_error != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Column(
                children: [
                  Text(
                    _error!,
                    style: GoogleFonts.montserrat(color: AppColors.subtitle),
                  ),
                  TextButton(
                    onPressed: _loadTrips,
                    child: const Text('Tentar novamente'),
                  ),
                ],
              ),
            )
          else if (_ridesDisponiveis.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Text(
                'Nenhuma viagem disponível.',
                style: GoogleFonts.montserrat(color: AppColors.subtitle),
              ),
            )
          else
            for (final ride in _ridesDisponiveis)
              TripCard(
                trip: Trip.fromRide(ride),
                buttonLabel: 'Pegar carona',
                onCheck: () => _onCheckTrip(ride),
              ),
        ],
      ),
    );
  }
}
