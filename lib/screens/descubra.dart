import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../components/button/wide_button.dart';
import '../components/inputs/input_number.dart';
import '../components/notification.dart';
import '../components/trip_details.dart'; // Trip e TripCard
import '../data/models/ride.dart';
import '../data/repositories/ride_repository.dart';
import '../data/repositories/vehicle_repository.dart';
import '../screens/registrar_veiculo.dart';
import '../theme/app_colors.dart';
import 'ride_details.dart';

// filtro da tela Descubra.
enum _SortOption {
  tituloAz('Título (A–Z)'),
  menorPreco('Menor preço'),
  dataProxima('Data mais próxima'),
  dataLonginqua('Data mais distante');

  const _SortOption(this.label);
  final String label;
}


class Descubra extends StatefulWidget {
  const Descubra({super.key});

  @override
  State<Descubra> createState() => _DescubraState();
}

class _DescubraState extends State<Descubra>
    with SingleTickerProviderStateMixin {
  final RideRepository _rides = const RideRepository();
  final VehicleRepository _vehicles = const VehicleRepository();

  late final TabController _tabController;
  List<Ride> _requestedTrips = [];
  List<Ride> _offeredRides = [];
  bool _loading = true;
  String? _error;

  _SortOption? _sortOption;
  DateTime? _selectedDate;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadTrips();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadTrips() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final results = await Future.wait([
        _rides.listOpenRequestsFromOthers(),
        _rides.listAvailableOffersWithSeats(),
      ]);
      if (!mounted) return;
      setState(() {
        _requestedTrips = results[0];
        _offeredRides = results[1];
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Não foi possível carregar as viagens.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<Ride> _filtered(List<Ride> source) {
    var rides = List<Ride>.from(source);

    final date = _selectedDate;
    if (date != null) {
      rides = rides.where((r) {
        final at = r.departsAt ?? r.createdAt;
        return at != null &&
            at.year == date.year &&
            at.month == date.month &&
            at.day == date.day;
      }).toList();
    }

    switch (_sortOption) {
      case _SortOption.tituloAz:
        rides.sort((a, b) =>
            a.destination.toLowerCase().compareTo(b.destination.toLowerCase()));
        break;
      case _SortOption.menorPreco:
        rides.sort((a, b) => a.price.compareTo(b.price));
        break;
      case _SortOption.dataProxima:
        rides.sort((a, b) => _dateOf(a).compareTo(_dateOf(b)));
        break;
      case _SortOption.dataLonginqua:
        rides.sort((a, b) => _dateOf(b).compareTo(_dateOf(a)));
        break;
      case null:
        break;
    }

    return rides;
  }

  DateTime _dateOf(Ride ride) =>
      ride.departsAt ?? ride.createdAt ?? DateTime(2100);
  bool get _hasFilters => _sortOption != null || _selectedDate != null;

  Future<void> _openFilter() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) {
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Filtrar',
                    style: GoogleFonts.montserrat(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: AppColors.colorSecondary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  RadioGroup<_SortOption>(
                    groupValue: _sortOption,
                    onChanged: (value) =>
                        setSheetState(() => _sortOption = value),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final option in _SortOption.values)
                          RadioListTile<_SortOption>(
                            title: Text(option.label),
                            value: option,
                            activeColor: AppColors.colorPrimary,
                          ),
                      ],
                    ),
                  ),
                  ListTile(
                    leading: const Icon(Icons.calendar_month,
                        color: AppColors.colorPrimary),
                    title: const Text('Selecionar data'),
                    subtitle: Text(_selectedDate == null
                        ? 'Nenhuma'
                        : _formatDate(_selectedDate!)),
                    onTap: () async {
                      final now = DateTime.now();
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: _selectedDate ?? now,
                        firstDate: DateTime(now.year - 1),
                        lastDate: now.add(const Duration(days: 365)),
                      );
                      if (picked != null) {
                        setSheetState(() => _selectedDate = picked);
                      }
                    },
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => setSheetState(() {
                            _sortOption = null;
                            _selectedDate = null;
                          }),
                          child: const Text('Limpar'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.colorPrimary,
                            foregroundColor: Colors.white,
                          ),
                          onPressed: () => Navigator.of(sheetContext).pop(),
                          child: const Text('Aplicar'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    if (mounted) setState(() {});
  }

  String _formatDate(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';

  String _formatTime(DateTime at) =>
      '${at.hour.toString().padLeft(2, '0')}:${at.minute.toString().padLeft(2, '0')}';

  void _openOfferDetails(Ride ride) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            RideDetailsScreen(ride: ride, mode: RideDetailsMode.offer),
      ),
    );
  }

  Future<void> _openRequestDetails(Ride ride) async {
    String requesterName = 'Carregando...';
    try {
      requesterName = await _rides.getRequesterName(ride.userId);
    } catch (_) {
      requesterName = 'Passageiro UniDrive';
    }
    if (!mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) {
        final small =
            GoogleFonts.montserrat(fontSize: 12, color: AppColors.subtitle);
        final value = GoogleFonts.montserrat(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: AppColors.text,
        );
        final at = ride.departsAt ?? ride.createdAt ?? DateTime.now();
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.border,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Detalhes da solicitação',
                  style: GoogleFonts.montserrat(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppColors.colorSecondary,
                  ),
                ),
                const SizedBox(height: 16),
                Text('Solicitante', style: small),
                Text(requesterName, style: value),
                const SizedBox(height: 10),
                Text('Origem', style: small),
                Text(ride.origin, style: value),
                const SizedBox(height: 10),
                Text('Destino', style: small),
                Text(ride.destination, style: value),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Data', style: small),
                          Text(_formatDate(at), style: value),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Hora', style: small),
                          Text(_formatTime(at), style: value),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text('Passageiros', style: small),
                Text('${ride.seats}', style: value),
                const SizedBox(height: 20),
                WideButton(
                  label: 'Oferecer carona',
                  color: AppColors.colorPrimary,
                  centered: true,
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    _offerRideForRequest(ride);
                  },
                ),
                const SizedBox(height: 10),
                WideButton(
                  label: 'Solicitar carona',
                  color: AppColors.colorSecondary,
                  centered: true,
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    _requestSameRoute(ride);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _offerRideForRequest(Ride ride) async {
    bool hasVehicle = false;
    try {
      hasVehicle = await _vehicles.hasVehicle();
    } catch (_) {
      _msg('Não foi possível verificar seu veículo.');
      return;
    }
    if (!mounted) return;
    if (!hasVehicle) {
      await NotificationDialog.show(
        context,
        icon: Icons.directions_car_outlined,
        iconColor: AppColors.colorPrimary,
        title: 'Cadastre um veículo',
        message:
            'Para oferecer carona, você precisa registrar um carro primeiro.',
        actions: [
          const NotificationAction(label: 'Agora não', outlined: true),
          NotificationAction(
            label: 'Registrar veículo',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const RegistrarVeiculo()),
              );
            },
          ),
        ],
      );
      return;
    }

    int seats = 1;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) {
          return AlertDialog(
            title: const Text('Oferecer carona'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Deseja realmente oferecer carona para esta viagem? '
                  'Informe quantas vagas você tem disponíveis. '
                  'As solicitações serão confirmadas automaticamente por ordem de solicitação.',
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Text('Vagas disponíveis: '),
                    const SizedBox(width: 8),
                    InputNumber(
                      value: seats,
                      min: 1,
                      max: 8,
                      onChanged: (v) => setD(() => seats = v),
                    ),
                  ],
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancelar'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Confirmar'),
              ),
            ],
          );
        },
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      // Cria oferta do motorista para essa rota.
      final offerId = await _rides.createOffer(
        origin: ride.origin,
        destination: ride.destination,
        originLat: ride.originLat,
        originLng: ride.originLng,
        destinationLat: ride.destinationLat,
        destinationLng: ride.destinationLng,
        seats: seats,
        price: ride.price,
        departsAt: ride.departsAt,
      );

      // Aceita automaticamente solicitações pendentes por ordem de solicitação,
      // vincula cada uma a oferta criada (o banco controla as vagas).
      final accepted = await _rides.acceptMatchingRequests(
        target: ride,
        availableSeats: seats,
        offerId: offerId,
      );
      if (!mounted) return;
      await NotificationDialog.show(
        context,
        icon: Icons.check_circle_outline,
        iconColor: AppColors.colorGreen,
        title: 'Carona oferecida!',
        message: accepted > 0
            ? 'Sua oferta foi registrada e $accepted solicitação(ões) foram confirmadas automaticamente por ordem de solicitação. '
                'O(s) solicitante(s) foram avisados e a viagem foi para "Em andamento".'
            : 'Sua oferta foi registrada. Quando houver solicitações compatíveis e vagas disponíveis, elas poderão ser confirmadas.',
        actions: const [NotificationAction(label: 'OK')],
      );
      _loadTrips();
    } catch (_) {
      _msg('Não foi possível oferecer a carona.');
    }
  }

  Future<void> _requestSameRoute(Ride ride) async {
    try {
      await _rides.createRequest(
        origin: ride.origin,
        destination: ride.destination,
        originLat: ride.originLat,
        originLng: ride.originLng,
        destinationLat: ride.destinationLat,
        destinationLng: ride.destinationLng,
        seats: 1,
        price: ride.price,
        departsAt: ride.departsAt,
      );
      if (!mounted) return;
      await NotificationDialog.show(
        context,
        icon: Icons.hourglass_top,
        iconColor: AppColors.colorPrimary,
        title: 'Solicitação enviada',
        message:
            'Sua viagem foi solicitada, mas ainda não está confirmada. '
            'Aguarde: você será avisado quando a solicitação for aceita e houver vagas disponíveis.',
        actions: const [NotificationAction(label: 'OK')],
      );
      _loadTrips();
    } catch (e) {
      final msg = e is StateError
          ? (e.message)
          : 'Não foi possível solicitar a viagem.';
      _msg(msg);
    }
  }

  void _msg(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      extendBody: true,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        title: Text(
          'Descubra',
          style: GoogleFonts.montserrat(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: AppColors.text,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.filter_list),
            tooltip: 'Filtrar',
            color: _hasFilters ? AppColors.colorPrimary : AppColors.subtitle,
            onPressed: _openFilter,
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          labelColor: AppColors.colorPrimary,
          unselectedLabelColor: AppColors.subtitle,
          indicatorColor: AppColors.colorPrimary,
          tabs: const [
            Tab(text: 'Viagens solicitadas'),
            Tab(text: 'Caronas oferecidas'),
          ],
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _error!,
                        style:
                            GoogleFonts.montserrat(color: AppColors.subtitle),
                      ),
                      TextButton(
                        onPressed: _loadTrips,
                        child: const Text('Tentar novamente'),
                      ),
                    ],
                  ),
                )
              : TabBarView(
                  controller: _tabController,
                  children: [
                    _buildList(_filtered(_requestedTrips), isRequest: true),
                    _buildList(_filtered(_offeredRides), isRequest: false),
                  ],
                ),
    );
  }

  Widget _buildList(List<Ride> rides, {required bool isRequest}) {
    if (rides.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            _hasFilters
                ? 'Nenhum resultado com esses filtros.'
                : (isRequest
                    ? 'Nenhuma viagem solicitada por outros usuários.'
                    : 'Nenhuma carona oferecida por outros usuários.'),
            style: GoogleFonts.montserrat(color: AppColors.subtitle),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadTrips,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 120),
        itemCount: rides.length,
        itemBuilder: (context, index) {
          final ride = rides[index];
          return TripCard(
            trip: Trip.fromRide(ride),
            buttonLabel: 'Conferir',
            onCheck: () => isRequest
                ? _openRequestDetails(ride)
                : _openOfferDetails(ride),
          );
        },
      ),
    );
  }
}
