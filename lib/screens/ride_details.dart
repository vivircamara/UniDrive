import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:latlong2/latlong.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../components/button/wide_button.dart';
import '../components/map_overlay.dart';
import '../components/notification.dart';
import '../data/models/ride.dart';
import '../data/repositories/ride_repository.dart';
import '../models/ride_models.dart';
import '../service/map_config.dart';
import '../service/route_service.dart';
import '../theme/app_colors.dart';


enum RideDetailsMode {
  // Oferta disponível 
  offer,
  // Solicitação pendente 
  request,
  // Carona em andamento
  inProgress,
  // Corrida encerrada 
  history,
  //Carona expirada
  expired,
}

class RideDetailsScreen extends StatefulWidget {
  const RideDetailsScreen({
    super.key,
    required this.ride,
    this.passengers = 1,
    this.mode = RideDetailsMode.offer,
  });

  final Ride ride;
  final int passengers;
  final RideDetailsMode mode;

  @override
  State<RideDetailsScreen> createState() => _RideDetailsScreenState();
}

class _RideDetailsScreenState extends State<RideDetailsScreen> {
  final _rides = const RideRepository();
  final _screenshotKey = GlobalKey();

  List<LatLng> _routePoints = [];
  DriverDetails _driver = const DriverDetails();
  bool _requesting = false;
  bool _deleting = false;

  LatLng? get _origin => _latLng(widget.ride.originLat, widget.ride.originLng);
  LatLng? get _destination =>
      _latLng(widget.ride.destinationLat, widget.ride.destinationLng);

  // Data/hora de partida já ultrapassada: a carona não aceita mais ações.
  bool get _isExpired {
    final at = widget.ride.departsAt;
    return at != null && at.isBefore(DateTime.now());
  }

  // O usuário autenticado é o motorista desta oferta.
  bool get _isOwnOffer => _rides.isOwnOffer(widget.ride);

  LatLng? _latLng(double? lat, double? lng) =>
      (lat != null && lng != null) ? LatLng(lat, lng) : null;

  @override
  void initState() {
    super.initState();
    _loadRoute();
    _loadDriver();
  }

  Future<void> _loadRoute() async {
    final from = _origin;
    final to = _destination;
    if (from == null || to == null) return;
    try {
      final points = await RouteService.route(from, to);
      if (mounted) setState(() => _routePoints = points);
    } catch (_) {
      if (mounted) setState(() => _routePoints = [from, to]);
    }
  }
 
  Future<void> _loadDriver() async {
    try {
      final details = await _rides.getDriverDetails(widget.ride.userId);
      if (mounted) setState(() => _driver = details);
    } catch (_) {
  
    }
  }

  // print do detalhes da rota
  Future<void> _takeScreenshot() async {
    try {
      final render = _screenshotKey.currentContext?.findRenderObject();
      if (render is! RenderRepaintBoundary) return;

      final image = await render.toImage(pixelRatio: 2.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) return;

      final dir = await getTemporaryDirectory();
      final file = File(
        '${dir.path}/unidrive_rota_${DateTime.now().millisecondsSinceEpoch}.png',
      );
      await file.writeAsBytes(byteData.buffer.asUint8List(), flush: true);

      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'image/png')],
          subject: 'Detalhes da rota UniDrive',
        ),
      );
    } catch (_) {
      if (mounted) _message('Não foi possível tirar o print da tela.');
    }
  }

  String get _departureLabel {
    final at = widget.ride.departsAt;
    if (at == null) return 'a combinar';
    return '${at.day.toString().padLeft(2, '0')}/'
        '${at.month.toString().padLeft(2, '0')} às '
        '${at.hour.toString().padLeft(2, '0')}:'
        '${at.minute.toString().padLeft(2, '0')}';
  }

    Future<void> _requestRide() async {
    if (_isOwnOffer) {
      _message('Você não pode solicitar a própria carona.');
      return;
    }
    if (_isExpired) {
      _message('Esta carona expirou e não pode mais ser solicitada.');
      return;
    }
    setState(() => _requesting = true);
    try {
      // Oferta já disponível: vincula ao motorista e vai para "Em andamento".
      await _rides.requestExistingOffer(
        offer: widget.ride,
        passengers: widget.passengers,
      );
      if (!mounted) return;

      await NotificationDialog.show(
        context,
        icon: Icons.check_circle_outline,
        iconColor: AppColors.colorGreen,
        title: 'Carona solicitada!',
        message: 'Sua carona foi confirmada e está em andamento. '
            'O motorista recebeu a notificação da sua solicitação.',
        actions: const [NotificationAction(label: 'OK')],
      );
      if (!mounted) return;
      Navigator.of(context).popUntil((route) => route.isFirst);
    } catch (e) {
      if (mounted) {
        final msg = e is StateError
            ? e.message
            : 'Não foi possível solicitar a carona.';
        _message(msg);
      }
    } finally {
      if (mounted) setState(() => _requesting = false);
    }
  }
  // confirmação do cancelamento a solicitação.
  Future<void> _confirmCancelRequest() async {
    if (_isExpired) {
      _message('Esta carona expirou e só pode ser excluída pelo histórico.');
      return;
    }
    if (_cancelBlockedByTime) {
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
          label: 'Sim, cancelar',
          color: AppColors.colorRed,
          onPressed: _cancelRequest,
        ),
      ],
    );
  }

  bool get _cancelBlockedByTime {
    final at = widget.ride.departsAt;
    if (at == null) return false;
    return DateTime.now().isAfter(at.subtract(const Duration(minutes: 10)));
  }

  // Cancela a solicitação no banco e volta ao histórico.
  Future<void> _cancelRequest() async {
    if (_cancelBlockedByTime) {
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

    final id = widget.ride.id;
    if (id == null) {
      _message('Não foi possível cancelar a carona.');
      return;
    }

    setState(() => _requesting = true);
    try {
      await _rides.cancel(id);
      if (!mounted) return;
      await NotificationDialog.show(
        context,
        icon: Icons.check_circle_outline,
        iconColor: AppColors.colorGreen,
        title: 'Carona cancelada',
        message: 'Sua solicitação foi cancelada e movida para "Canceladas".',
        actions: const [NotificationAction(label: 'OK')],
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (_) {
      if (mounted) _message('Não foi possível cancelar a carona.');
    } finally {
      if (mounted) setState(() => _requesting = false);
    }
  }

  Future<void> _confirmCompleteRide() async {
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
          label: 'Confirmar conclusão',
          color: AppColors.colorGreen,
          onPressed: _completeRide,
        ),
      ],
    );
  }

  Future<void> _completeRide() async {
    final id = widget.ride.id;
    if (id == null) {
      _message('Não foi possível concluir a carona.');
      return;
    }
    setState(() => _requesting = true);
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
      Navigator.of(context).pop(true);
    } catch (_) {
      if (mounted) _message('Não foi possível concluir a carona.');
    } finally {
      if (mounted) setState(() => _requesting = false);
    }
  }

  // Confirma a exclusão definitiva de uma carona expirada
  Future<void> _confirmDelete() async {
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
          onPressed: _deleteRide,
        ),
      ],
    );
  }

  Future<void> _deleteRide() async {
    final id = widget.ride.id;
    if (id == null) {
      _message('Não foi possível excluir a carona.');
      return;
    }

    setState(() => _deleting = true);
    try {
  
      // if (!id.startsWith('mock-')) await _rides.archive(id);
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
      Navigator.of(context).pop(true);
    } catch (_) {
      if (mounted) _message('Não foi possível excluir a carona.');
    } finally {
      if (mounted) setState(() => _deleting = false);
    }
  }

  void _message(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    final small = GoogleFonts.montserrat(
      fontSize: 12,
      color: AppColors.subtitle,
    );
    final value = GoogleFonts.montserrat(
      fontSize: 15,
      fontWeight: FontWeight.w600,
      color: AppColors.text,
    );
    // Carona expirada
    final expired = widget.mode == RideDetailsMode.expired || _isExpired;
    final ownOffer = _isOwnOffer && widget.mode == RideDetailsMode.offer;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text('Detalhes da rota'),
        backgroundColor: AppColors.colorPrimary,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.camera_alt),
            tooltip: 'Tirar print da tela',
            onPressed: _takeScreenshot,
          ),
        ],
      ),
      body: RepaintBoundary(
        key: _screenshotKey,
        child: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_origin != null && _destination != null)
                        _buildMap()
                      else
                        Container(
                          height: 96,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: AppColors.colorTerciary,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            'Mapa indisponível: coordenadas não informadas.',
                            style: small,
                            textAlign: TextAlign.center,
                          ),
                        ),
                      const SizedBox(height: 16),
                      _buildDriverCard(small, value),
                      const SizedBox(height: 16),
                      _detail('Origem', widget.ride.origin, value, small),
                      _detail('Destino', widget.ride.destination, value, small),
                      _detail('Saída', _departureLabel, value, small),
                      _detail('Vagas', '${widget.ride.seats}', value, small),
                      _detail(
                        'Passageiros',
                        '${widget.passengers}',
                        value,
                        small,
                      ),
                      _detail(
                        'Valor por passageiro',
                        formatBRL(widget.ride.price),
                        value,
                        small,
                      ),
                      if (!expired && ownOffer) ...[
                        const SizedBox(height: 8),
                        _buildWarning(
                          icon: Icons.info_outline,
                          message: 'Esta carona foi oferecida por você. '
                              'Não é possível solicitar a própria carona.',
                        ),
                      ] else if (!expired &&
                          (widget.mode == RideDetailsMode.offer ||
                              widget.mode == RideDetailsMode.request)) ...[
                        const SizedBox(height: 8),
                        _buildWarning(),
                      ],
                    ],
                  ),
                ),
              ),
              if (expired)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  child: WideButton(
                    label: _deleting ? 'Excluindo...' : 'Excluir carona',
                    color: AppColors.colorRed,
                    centered: true,
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    onPressed: _deleting ? null : _confirmDelete,
                  ),
                )
              else if (widget.mode == RideDetailsMode.inProgress)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        margin: const EdgeInsets.only(bottom: 12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFF4E5),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFFFD58A)),
                        ),
                        child: Text(
                          'Atenção: conclua a carona somente após ter usufruído do serviço. '
                          'O não cumprimento pode impedir que uma nova carona seja solicitada. '
                          'Cancelamento não é permitido com menos de 10 minutos antes do início da viagem.',
                          style: GoogleFonts.montserrat(fontSize: 11, color: const Color(0xFF7A4A00), height: 1.4),
                        ),
                      ),
                      WideButton(
                        label: _requesting ? 'Processando...' : 'Carona concluída',
                        color: AppColors.colorGreen,
                        centered: true,
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        onPressed: _requesting ? null : _confirmCompleteRide,
                      ),
                      const SizedBox(height: 12),
                      WideButton(
                        label: 'Cancelar carona',
                        color: AppColors.colorRed,
                        centered: true,
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        onPressed: _requesting ? null : _confirmCancelRequest,
                      ),
                    ],
                  ),
                )
              else if (widget.mode != RideDetailsMode.history)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (widget.mode == RideDetailsMode.offer && !ownOffer)
                        WideButton(
                          label: _requesting ? 'Enviando...' : 'Solicitar carona',
                          color: AppColors.colorPrimary,
                          centered: true,
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                          onPressed: _requesting ? null : _requestRide,
                        ),
                      if (widget.mode == RideDetailsMode.offer && !ownOffer)
                        const SizedBox(height: 12),
                      WideButton(
                        label: 'Cancelar',
                        color: AppColors.colorRed,
                        centered: true,
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        onPressed: _requesting
                            ? null
                            : widget.mode == RideDetailsMode.request
                                ? _confirmCancelRequest
                                : () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  // Mapa com pinos na origem/destino e linha tracejada seguindo a rota.

  Widget _buildMap() {
    final from = _origin!;
    final to = _destination!;
    final line = _routePoints.isNotEmpty ? _routePoints : [from, to];

    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        height: 220,
        child: FlutterMap(
          options: MapOptions(
            backgroundColor: AppColors.mapBase,
            initialCameraFit: CameraFit.bounds(
              bounds: LatLngBounds.fromPoints([from, to]),
              padding: const EdgeInsets.all(24),
            ),
            interactionOptions: const InteractionOptions(
              flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
            ),
          ),
          children: [
            TileLayer(
              urlTemplate: MapConfig.tileUrl,
              userAgentPackageName: MapConfig.userAgentPackage,
            ),
            PolylineLayer(
              polylines: [
                Polyline(
                  points: line,
                  strokeWidth: 4,
                  color: AppColors.colorPrimary,
                  pattern: StrokePattern.dashed(segments: [12, 8]),
                ),
              ],
            ),
            MarkerLayer(
              markers: [
                MapMarkers.pin(from, color: AppColors.colorGreen),
                MapMarkers.pin(to, color: AppColors.colorRed),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDriverCard(TextStyle small, TextStyle value) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.colorWhite,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.person, color: AppColors.colorPrimary),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Motorista', style: small),
                    Text(_driver.driverName, style: value),
                  ],
                ),
              ),
            ],
          ),
          const Divider(height: 20),
          Row(
            children: [
              Expanded(
                child: _detail(
                  'Tipo de veículo',
                  _driver.vehicleType,
                  value,
                  small,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _detail('Marca', _driver.brand, value, small),
              ),
            ],
          ),
          Row(
            children: [
              Expanded(child: _detail('Cor', _driver.color, value, small)),
              const SizedBox(width: 12),
              Expanded(
                child: _detail('Ano', _driver.yearLabel, value, small),
              ),
              const SizedBox(width: 12),
              Expanded(child: _detail('Placa', _driver.plate, value, small)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildWarning({
    IconData icon = Icons.warning_amber_rounded,
    String message = 'Atenção: se você solicitar uma carona e não a usar, '
        'poderá ficar impedido de solicitar uma nova carona. Use com '
        'consciência.',
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF4E5),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFFFD58A)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: const Color(0xFFB26A00), size: 22),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: GoogleFonts.montserrat(
                fontSize: 11,
                color: const Color(0xFF7A4A00),
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _detail(
    String label,
    String text,
    TextStyle valueStyle,
    TextStyle labelStyle,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: labelStyle),
          const SizedBox(height: 2),
          Text(text, style: valueStyle),
        ],
      ),
    );
  }
}
