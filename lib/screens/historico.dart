import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../components/button/small_button.dart';
import '../components/button/wide_button.dart';
import '../components/notification.dart';
import '../components/trip_details.dart'; // Trip e TripCard
import '../data/models/ride.dart';
import '../data/repositories/ride_repository.dart';
import '../models/ride_models.dart';
import '../theme/app_colors.dart';
import 'ride_details.dart';
import 'solicitar_nova_carona.dart';

String _dateLabel(DateTime? at) {
  if (at == null) return 'Data a combinar';
  return '${at.day.toString().padLeft(2, '0')}/'
      '${at.month.toString().padLeft(2, '0')}/${at.year}';
}

String _timeLabel(DateTime? at) {
  if (at == null) return '--:--';
  return '${at.hour.toString().padLeft(2, '0')}:'
      '${at.minute.toString().padLeft(2, '0')}';
}

class Historico extends StatefulWidget {
  const Historico({super.key});

  @override
  State<Historico> createState() => _HistoricoState();
}

class _HistoricoState extends State<Historico>
    with SingleTickerProviderStateMixin {
  static const _tabs = [
    'Solicitadas',
    'Oferecidas',
    'Em andamento',
    'Concluídas',
    'Canceladas',
    'Expirados',
  ];
  final RideRepository _rides = const RideRepository();
  late final TabController _tabController;
  Timer? _expiryTimer;

  List<Ride> _solicitadas = [];
  List<Ride> _oferecidas = [];
  List<Ride> _emAndamento = [];
  List<Ride> _concluidas = [];
  List<Ride> _canceladas = [];
  List<Ride> _expirados = [];
  final Map<String, DriverDetails> _drivers = {};
  bool _notifiedDriver = false;
  bool _notifiedPassenger = false;

  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: _tabs.length, vsync: this);
    _loadHistory();
  }

  @override
  void dispose() {
    _expiryTimer?.cancel();
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadHistory({bool showLoader = true}) async {
    if (showLoader) setState(() => _loading = true);
    setState(() => _error = null);

    try {
   
      final rides = await _rides.listMyRides();

      // corridas concluídas 
      final drivers = <String, DriverDetails>{};
      for (final ride in rides.where((r) => r.status == 'completed')) {
        final driverId = ride.kind == 'offer' ? ride.userId : ride.driverId;
        if (driverId == null) continue;
        try {
          drivers[driverId] = await _rides.getDriverDetails(driverId);
        } catch (_) {
          // Mantém os dados padrão 
        }
      }

      // Notifica motorista sobre novas solicitações nas caronas que ele ofereceu.
      List<Ride> incoming = [];
      try {
        incoming = await _rides.listIncomingRequestsForDriver();
      } catch (_) {
        // Ignora falha na notificação do motorista.
      }

      if (!mounted) return;
      setState(() {
        _drivers
          ..clear()
          ..addAll(drivers);
        _solicitadas = rides
            .where((r) =>
                r.kind == 'request' && r.status == 'open' && !_isExpired(r))
            .toList();
        _oferecidas = rides
            .where((r) => r.kind == 'offer' && !_finished(r) && !_isExpired(r))
            .toList();
        _emAndamento = rides
            .where((r) =>
                r.kind == 'request' && r.status == 'matched' && !_isExpired(r))
            .toList();
        _concluidas = rides.where((r) => r.status == 'completed').toList();
        _canceladas = rides.where((r) => r.status == 'canceled').toList();
        _expirados = rides.where(_isExpired).toList();
      });
      _scheduleExpiryRefresh(rides);
      await _notifyDriverAboutIncoming(incoming);
      await _notifyPassengerAboutAccepted(rides);
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Não foi possível carregar o histórico.');
    } finally {
      if (showLoader && mounted) setState(() => _loading = false);
    }
  }

  bool _finished(Ride ride) =>
      ride.status == 'completed' || ride.status == 'canceled';

  // Carona data/hora de partida já passou (vai para "Expirados").
  bool _isExpired(Ride ride) {
    final at = ride.departsAt;
    return !_finished(ride) && at != null && at.isBefore(DateTime.now());
  }

  // Recarrega o histórico quando a próxima carona expirar, para que ela seja movido automaticamente para Expirados
  void _scheduleExpiryRefresh(List<Ride> rides) {
    _expiryTimer?.cancel();
    final now = DateTime.now();
    DateTime? next;
    for (final ride in rides) {
      if (_finished(ride)) continue;
      final at = ride.departsAt;
      if (at == null || !at.isAfter(now)) continue;
      if (next == null || at.isBefore(next)) next = at;
    }
    if (next == null) return;
    _expiryTimer = Timer(
      next.difference(now) + const Duration(seconds: 1),
      () {
        if (mounted) _loadHistory(showLoader: false);
      },
    );
  }

  DriverDetails _driverFor(Ride ride) {
    final driverId = ride.kind == 'offer' ? ride.userId : ride.driverId;
    if (driverId == null) return const DriverDetails();
    return _drivers[driverId] ?? const DriverDetails();
  }


  // Se a carona for excluída na tela de detalhes, recarrega a lista.
  Future<void> _openDetails(Ride ride, RideDetailsMode mode) async {
    final deleted = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => RideDetailsScreen(ride: ride, mode: mode),
      ),
    );
    if (deleted != true || !mounted) return;
    _loadHistory(showLoader: false);
  }

  // Confirma a exclusão definitiva de uma carona expirada.
  Future<void> _confirmDelete(Ride ride) async {
    await NotificationDialog.show(
      context,
      icon: Icons.delete_outline,
      iconColor: AppColors.colorRed,
      title: 'Excluir carona?',
      message: 'Esta carona expirada será removida do seu histórico. '
          'Essa ação não pode ser desfeita.',
      actions: [
        const NotificationAction(label: 'Não', outlined: true),
        NotificationAction(
          label: 'Excluir',
          color: AppColors.colorRed,
          onPressed: () => _deleteRide(ride),
        ),
      ],
    );
  }

  Future<void> _deleteRide(Ride ride) async {
    final id = ride.id;
    if (id == null) {
      _message('Não foi possível excluir a carona.');
      return;
    }

    try {
      // A carona é arquivada (some do histórico, mas continua contando nos indicadores do painel administrativo).
      await _rides.archive(id);
      if (!mounted) return;
      await NotificationDialog.show(
        context,
        icon: Icons.check_circle_outline,
        iconColor: AppColors.colorGreen,
        title: 'Carona excluída',
        message: 'A carona expirada foi removida do seu histórico.',
        actions: const [NotificationAction(label: 'OK')],
      );
      if (!mounted) return;
      _loadHistory(showLoader: false);
    } catch (_) {
      _message('Não foi possível excluir a carona.');
    }
  }

  void _message(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _notifyPassengerAboutAccepted(List<Ride> rides) async {
    if (_notifiedPassenger || !mounted) return;
    final accepted = rides.where((r) => r.kind == 'request' && r.status == 'matched' && !_isExpired(r)).toList();
    if (accepted.isEmpty) return;
    _notifiedPassenger = true;
    final first = accepted.first;
    final msg = accepted.length == 1
        ? 'Sua solicitação (${first.origin} → ${first.destination}) foi aceita. Confira em "Em andamento".'
        : '${accepted.length} solicitações foram aceitas. Confira em "Em andamento".';
    await NotificationDialog.show(
      context,
      icon: Icons.check_circle_outline,
      iconColor: AppColors.colorGreen,
      title: 'Solicitação aceita!',
      message: msg,
      actions: const [NotificationAction(label: 'OK')],
    );
  }

  Future<void> _notifyDriverAboutIncoming(List<Ride> incoming) async {
    if (_notifiedDriver || incoming.isEmpty || !mounted) return;
    _notifiedDriver = true;
    final first = incoming.first;
    final count = incoming.length;
    final msg = count == 1
        ? 'Um passageiro solicitou a carona "${first.origin} → ${first.destination}". Confira em "Oferecidas".'
        : '$count passageiros solicitaram caronas que você ofereceu. Confira em "Oferecidas".';
    await NotificationDialog.show(
      context,
      icon: Icons.notifications_active_outlined,
      iconColor: AppColors.colorPrimary,
      title: 'Nova solicitação de carona',
      message: msg,
      actions: const [NotificationAction(label: 'OK')],
    );
  }

  bool _canCancelRide(Ride ride) {
    final at = ride.departsAt;
    if (at == null) return true;
    return !DateTime.now().isAfter(at.subtract(const Duration(minutes: 10)));
  }

  Future<void> _confirmCancelFromHistory(Ride ride) async {
    if (!_canCancelRide(ride)) {
      await NotificationDialog.show(
        context,
        icon: Icons.warning_amber_rounded,
        iconColor: const Color(0xFFB26A00),
        title: 'Cancelamento não permitido',
        message:
            'Não é possível cancelar a carona com menos de 10 minutos de antecedência do início da viagem.',
        actions: const [NotificationAction(label: 'OK')],
      );
      return;
    }

    await NotificationDialog.show(
      context,
      icon: Icons.help_outline,
      iconColor: AppColors.colorRed,
      title: 'Cancelar carona?',
      message: 'Deseja cancelar esta carona? Ela será movida para "Canceladas".',
      actions: [
        const NotificationAction(label: 'Não', outlined: true),
        NotificationAction(
          label: 'Cancelar carona',
          color: AppColors.colorRed,
          onPressed: () => _cancelRide(ride),
        ),
      ],
    );
  }

  Future<void> _cancelRide(Ride ride) async {
    final id = ride.id;
    if (id == null) {
      _message('Não foi possível cancelar a carona.');
      return;
    }
    try {
      await _rides.cancel(id);
      if (!mounted) return;
      await NotificationDialog.show(
        context,
        icon: Icons.check_circle_outline,
        iconColor: AppColors.colorGreen,
        title: 'Carona cancelada',
        message: 'Sua carona foi cancelada.',
        actions: const [NotificationAction(label: 'OK')],
      );
      if (!mounted) return;
      _loadHistory(showLoader: false);
    } catch (_) {
      _message('Não foi possível cancelar a carona.');
    }
  }

  Future<void> _confirmCompleteFromHistory(Ride ride) async {
    await NotificationDialog.show(
      context,
      icon: Icons.warning_amber_rounded,
      iconColor: const Color(0xFFB26A00),
      title: 'Concluir carona?',
      message:
          'A carona só pode ser concluída depois de você ter usufruído do serviço. '
          'O não cumprimento pode impedir que uma nova carona seja solicitada.',
      actions: [
        const NotificationAction(label: 'Voltar', outlined: true),
        NotificationAction(
          label: 'Concluir carona',
          color: AppColors.colorGreen,
          onPressed: () => _completeRide(ride),
        ),
      ],
    );
  }

  Future<void> _completeRide(Ride ride) async {
    final id = ride.id;
    if (id == null) {
      _message('Não foi possível concluir a carona.');
      return;
    }
    try {
      await _rides.complete(id);
      if (!mounted) return;
      await NotificationDialog.show(
        context,
        icon: Icons.check_circle_outline,
        iconColor: AppColors.colorGreen,
        title: 'Carona concluída',
        message: 'A carona foi marcada como concluída.',
        actions: const [NotificationAction(label: 'OK')],
      );
      if (!mounted) return;
      _loadHistory(showLoader: false);
    } catch (_) {
      _message('Não foi possível concluir a carona.');
    }
  }

  // Reagenda a carona oferecida: atualiza a data/hora da mesma carona.
  Future<void> _onRebook(Ride ride) async {
    final updated = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => SolicitarNovaCarona(
          rideToReschedule: ride,
          origin: PlaceItem(
            name: ride.origin,
            address: ride.origin,
            lat: ride.originLat,
            lng: ride.originLng,
          ),
          destination: PlaceItem(
            name: ride.destination,
            address: ride.destination,
            lat: ride.destinationLat,
            lng: ride.destinationLng,
          ),
        ),
      ),
    );
    if (updated == true && mounted) _loadHistory(showLoader: false);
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
          'Histórico',
          style: GoogleFonts.montserrat(
            fontSize: 18,
            fontWeight: FontWeight.w500,
            color: Colors.black,
          ),
        ),
      ),
      body: Column(
        children: [
          _buildTabBar(),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                    ? _buildError()
                    : TabBarView(
                        controller: _tabController,
                                                children: [
                          _buildRideList(
                            _solicitadas,
                            'Nenhuma carona solicitada ainda.',
                            buttonLabel: 'Conferir',
                            onAction: (ride) =>
                                _openDetails(ride, RideDetailsMode.request),
                          ),
                          _buildRideList(
                            _oferecidas,
                            'Nenhuma carona oferecida ainda.',
                            buttonLabel: 'Reagendar',
                            onAction: _onRebook,
                          ),
                          _buildInProgressList(),
                          _buildCompletedList(
                            _concluidas,
                            buttonLabel: 'Conferir',
                            onAction: (ride) =>
                                _openDetails(ride, RideDetailsMode.history),
                          ),
                          _buildRideList(
                            _canceladas,
                            'Nenhuma carona cancelada ainda.',
                            buttonLabel: 'Conferir',
                            onAction: (ride) =>
                                _openDetails(ride, RideDetailsMode.history),
                          ),
                          _buildExpiredList(),
                        ],
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabBar() {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.colorWhite,
        border: Border(
          bottom: BorderSide(color: AppColors.border, width: 0.6),
        ),
      ),
      child: TabBar(
        controller: _tabController,
        labelColor: AppColors.colorPrimary,
        unselectedLabelColor: AppColors.subtitle,
        labelStyle: GoogleFonts.montserrat(
          fontSize: 13,
          fontWeight: FontWeight.w700,
        ),
        unselectedLabelStyle: GoogleFonts.montserrat(
          fontSize: 13,
          fontWeight: FontWeight.w500,
        ),
        indicator: const UnderlineTabIndicator(
          borderSide: BorderSide(color: AppColors.colorPrimary, width: 3),
          insets: EdgeInsets.symmetric(horizontal: 20),
        ),
        isScrollable: true,
        tabAlignment: TabAlignment.start,
        tabs: const [
          Tab(text: 'Solicitadas'),
          Tab(text: 'Oferecidas'),
          Tab(text: 'Em andamento'),
          Tab(text: 'Concluídas'),
          Tab(text: 'Canceladas'),
          Tab(text: 'Expirados'),
        ],
      ),
    );
  }

  Widget _buildError() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            _error!,
            style: GoogleFonts.montserrat(color: AppColors.subtitle),
          ),
          TextButton(
            onPressed: () => _loadHistory(),
            child: const Text('Tentar novamente'),
          ),
        ],
      ),
    );
  }

  Widget _buildRideList(
    List<Ride> rides,
    String emptyMessage, {
    required String buttonLabel,
    required void Function(Ride) onAction,
  }) {
    return RefreshIndicator(
      onRefresh: () => _loadHistory(showLoader: false),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
        children: [
          if (rides.isEmpty) _emptyState(emptyMessage),
          for (final ride in rides)
            TripCard(
              trip: Trip(
                title: ride.origin,
                location: ride.destination,
                date: _dateLabel(ride.departsAt ?? ride.createdAt),
                time: _timeLabel(ride.departsAt ?? ride.createdAt),
                price: formatBRL(ride.price),
              ),
              buttonLabel: buttonLabel,
              onCheck: () => onAction(ride),
            ),
        ],
      ),
    );
  }

  //  caronas expiradas
  Widget _buildExpiredList() {
    return RefreshIndicator(
      onRefresh: () => _loadHistory(showLoader: false),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
        children: [
          if (_expirados.isEmpty) _emptyState('Nenhuma carona expirada.'),
          for (final ride in _expirados)
            _ExpiredRideCard(
              ride: ride,
              onDetails: () =>
                  _openDetails(ride, RideDetailsMode.expired),
              onDelete: () => _confirmDelete(ride),
            ),
        ],
      ),
    );
  }

  Widget _buildCompletedList(
    List<Ride> rides, {
    required String buttonLabel,
    required void Function(Ride) onAction,
  }) {
    return RefreshIndicator(
      onRefresh: () => _loadHistory(showLoader: false),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
        children: [
          if (rides.isEmpty)
            _emptyState('Nenhuma corrida concluída ainda.'),
          for (final ride in rides)
            _CompletedRideCard(
              ride: ride,
              driver: _driverFor(ride),
              buttonLabel: buttonLabel,
              onAction: () => onAction(ride),
            ),
        ],
      ),
    );
  }

  Widget _emptyState(String message) {
    return Padding(
      padding: const EdgeInsets.only(top: 48),
      child: Center(
        child: Text(
          message,
          textAlign: TextAlign.center,
          style: GoogleFonts.montserrat(color: AppColors.subtitle),
        ),
      ),
    );
  }

  Widget _buildInProgressList() {
    return RefreshIndicator(
      onRefresh: () => _loadHistory(showLoader: false),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF4E5),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFFFD58A)),
              ),
              child: Text(
                'Atenção: a carona só pode ser concluída depois de você ter usufruído do serviço. '
                'O não cumprimento pode impedir que uma nova carona seja solicitada. '
                'O cancelamento não é permitido com menos de 10 minutos antes do início da viagem.',
                style: GoogleFonts.montserrat(
                  fontSize: 11,
                  color: const Color(0xFF7A4A00),
                  height: 1.4,
                ),
              ),
            ),
          ),
          if (_emAndamento.isEmpty)
            _emptyState('Nenhuma carona em andamento.'),
          for (final ride in _emAndamento)
            _InProgressRideCard(
              ride: ride,
              onDetails: () => _openDetails(ride, RideDetailsMode.inProgress),
              onComplete: () => _confirmCompleteFromHistory(ride),
              onCancel: () => _confirmCancelFromHistory(ride),
            ),
        ],
      ),
    );
  }
}

class _InProgressRideCard extends StatelessWidget {
  const _InProgressRideCard({
    required this.ride,
    required this.onDetails,
    required this.onComplete,
    required this.onCancel,
  });

  final Ride ride;
  final VoidCallback onDetails;
  final VoidCallback onComplete;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final at = ride.departsAt ?? ride.createdAt;
    final small = GoogleFonts.montserrat(fontSize: 12, color: AppColors.subtitle);
    final value = GoogleFonts.montserrat(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.text);

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.colorWhite,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.directions_car, size: 20, color: AppColors.colorPrimary),
              const SizedBox(width: 6),
              Text(
                'Carona em andamento',
                style: GoogleFonts.montserrat(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.colorPrimary),
              ),
             
            ],
          ),
          const SizedBox(height: 12),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.trip_origin, size: 16, color: AppColors.colorGreen),
            const SizedBox(width: 8),
            Expanded(child: Text(ride.origin, style: value)),
          ]),
          const SizedBox(height: 8),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.location_on, size: 16, color: AppColors.colorRed),
            const SizedBox(width: 8),
            Expanded(child: Text(ride.destination, style: value)),
          ]),
          const SizedBox(height: 10),
          Row(children: [
            const Icon(Icons.calendar_today, size: 14, color: AppColors.colorSecondary),
            const SizedBox(width: 6),
            Text('${_dateLabel(at)}  ·  ${_timeLabel(at)}', style: small),
            const Spacer(),
            Text(formatBRL(ride.price), style: GoogleFonts.montserrat(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.colorSecondary)),
          ]),
          const SizedBox(height: 14),
          WideButton(
            label: 'Ver detalhes',
           
            color: AppColors.colorPrimary,
            centered: true,
            height: 42,
            fontSize: 14,
            onPressed: onDetails,
          ),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
              child: WideButton(
                label: 'Concluir carona',
                color: AppColors.colorGreen,
                centered: true,
                height: 42,
                fontSize: 13,
                onPressed: onComplete,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: WideButton(
                label: 'Cancelar carona',
                color: AppColors.colorRed,
                centered: true,
                height: 42,
                fontSize: 13,
                onPressed: onCancel,
              ),
            ),
          ]),
        ],
      ),
    );
  }
}

class _ExpiredRideCard extends StatelessWidget {
  const _ExpiredRideCard({
    required this.ride,
    required this.onDetails,
    required this.onDelete,
  });

  final Ride ride;
  final VoidCallback onDetails;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final at = ride.departsAt ?? ride.createdAt;
    final small = GoogleFonts.montserrat(
      fontSize: 12,
      color: AppColors.subtitle,
    );
    final value = GoogleFonts.montserrat(
      fontSize: 15,
      fontWeight: FontWeight.w600,
      color: AppColors.text,
    );

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.colorWhite,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(
                Icons.event_busy,
                size: 20,
                color: AppColors.colorSecondary,
              ),
              const SizedBox(width: 6),
              Text(
                'Carona expirada',
                style: GoogleFonts.montserrat(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.colorSecondary,
                ),
              ),
              const Spacer(),
              Text('${_dateLabel(at)}  ·  ${_timeLabel(at)}', style: small),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.trip_origin,
                size: 16,
                color: AppColors.colorGreen,
              ),
              const SizedBox(width: 8),
              Expanded(child: Text(ride.origin, style: value)),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.location_on,
                size: 16,
                color: AppColors.colorSecondary,
              ),
              const SizedBox(width: 8),
              Expanded(child: Text(ride.destination, style: value)),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
             
              const Spacer(),
              Text(
                formatBRL(ride.price),
                style: GoogleFonts.montserrat(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppColors.colorSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: SmallButton(
                  label: 'Conferir',
                  icon: Icons.visibility_outlined,
                  onPressed: onDetails,
                  radius: 24,
                  height: 42,
                  fontSize: 14,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: SizedBox(
                  height: 42,
                  child: OutlinedButton.icon(
                    onPressed: onDelete,
                    icon: const Icon(Icons.delete_outline, size: 18),
                    label: const Text('Excluir'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.colorRed,
                      side: const BorderSide(color: AppColors.colorRed),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(24),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

//corrida concluída 
class _CompletedRideCard extends StatelessWidget {
  const _CompletedRideCard({
    required this.ride,
    required this.driver,
    required this.buttonLabel,
    required this.onAction,
  });

  final Ride ride;
  final DriverDetails driver;
  final String buttonLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final at = ride.departsAt ?? ride.createdAt;
    final small = GoogleFonts.montserrat(
      fontSize: 12,
      color: AppColors.subtitle,
    );
    final value = GoogleFonts.montserrat(
      fontSize: 14,
      fontWeight: FontWeight.w600,
      color: AppColors.text,
    );

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.colorWhite,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(
                Icons.check_circle,
                size: 20,
                color: AppColors.colorGreen,
              ),
              const SizedBox(width: 6),
              Text(
                'Corrida concluída',
                style: GoogleFonts.montserrat(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.colorGreen,
                ),
              ),
              const Spacer(),
              Text('${_dateLabel(at)}  ·  ${_timeLabel(at)}', style: small),
            ],
          ),
          const SizedBox(height: 12),
          _addressRow(
            icon: Icons.radio_button_checked,
            iconColor: AppColors.colorGreen,
            address: ride.origin,
            small: small,
            value: value,
          ),
          const SizedBox(height: 8),
          _addressRow(
            icon: Icons.location_on,
            iconColor: AppColors.colorSecondary,
            address: ride.destination,
            small: small,
            value: value,
          ),
        
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(
                Icons.payments_outlined,
                size: 15,
                color: AppColors.colorSecondary,
              ),
              const SizedBox(width: 6),
              Text(
                'Valor pago: ${formatBRL(ride.price)}',
                style: GoogleFonts.montserrat(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppColors.colorSecondary,
                ),
              ),
            ],
          ),
          const Divider(height: 24),
          Row(
            children: [
              const Icon(
                Icons.person,
                size: 18,
                color: AppColors.colorPrimary,
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Motorista', style: small),
                  Text(driver.driverName, style: value),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _vehicleInfo('Tipo de veículo', driver.vehicleType,
                    small, value),
              ),
              Expanded(
                child: _vehicleInfo('Marca', driver.brand, small, value),
              ),
            ],
          ),
          Row(
            children: [
              Expanded(
                child: _vehicleInfo('Cor', driver.color, small, value),
              ),
              Expanded(
                child: _vehicleInfo('Placa', driver.plate, small, value),
              ),
            ],
          ),
          // const SizedBox(height: 16),
          // WideButton(
          //   label: buttonLabel,
          //   icon: Icons.replay,
          //   color: AppColors.colorPrimary,
          //   centered: true,
          //   height: 44,
          //   fontSize: 14,
          //   onPressed: onAction,
          // ),
        ],
      ),
    );
  }

  Widget _addressRow({
    required IconData icon,
    required Color iconColor,
    required String address,
    required TextStyle small,
    required TextStyle value,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: iconColor),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(address, style: value),
            ],
          ),
        ),
      ],
    );
  }

  Widget _vehicleInfo(
    String label,
    String text,
    TextStyle small,
    TextStyle value,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: small),
          Text(text, style: value),
        ],
      ),
    );
  }
}
