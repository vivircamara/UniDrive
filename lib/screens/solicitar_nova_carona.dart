import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:latlong2/latlong.dart';

import '../components/button/wide_button.dart';
import '../components/inputs/input_search_where.dart';
import '../components/inputs/input_text.dart';
import '../components/notification.dart';
import '../core/calculos/calculo_carona.dart';
import '../data/models/ride.dart';
import '../data/repositories/ride_repository.dart';
import '../models/ride_models.dart';
import '../service/geocoding_service.dart';
import '../service/route_service.dart';
import '../theme/app_colors.dart';


// a tela reagenda essa carona oferecida: só a data e a hora mudam, e a mesma linha é atualizada no banco.
class SolicitarNovaCarona extends StatefulWidget {
  const SolicitarNovaCarona({
    super.key,
    required this.origin,
    required this.destination,
    this.passengers = 1,
    this.rideToReschedule,
  });

  final PlaceItem origin;
  final PlaceItem destination;
  final int passengers;
  final Ride? rideToReschedule;

  @override
  State<SolicitarNovaCarona> createState() => _SolicitarNovaCaronaState();
}

class _SolicitarNovaCaronaState extends State<SolicitarNovaCarona> {
  final _formKey = GlobalKey<FormState>();
  final _rides = const RideRepository();

  late final TextEditingController _originController;
  late final TextEditingController _destinationController;
  final _dateController = TextEditingController();
  final _timeController = TextEditingController();
  late final TextEditingController _passengersController;

  DateTime? _date;
  TimeOfDay? _time;
  bool _saving = false;

  bool get _isReschedule => widget.rideToReschedule != null;

  @override
  void initState() {
    super.initState();
    _originController = TextEditingController(text: widget.origin.name);
    _destinationController =
        TextEditingController(text: widget.destination.name);
    _passengersController =
        TextEditingController(text: '${widget.passengers}');

    // Reagendar: começa com a data/hora atuais da carona.
    final departsAt = widget.rideToReschedule?.departsAt;
    if (departsAt != null) {
      _date = DateUtils.dateOnly(departsAt);
      _time = TimeOfDay.fromDateTime(departsAt);
      _dateController.text = _formatDate(departsAt);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _timeController.text = _time!.format(context);
      });
    }
  }

  String _formatDate(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/'
      '${d.month.toString().padLeft(2, '0')}/'
      '${d.year}';

  @override
  void dispose() {
    _originController.dispose();
    _destinationController.dispose();
    _dateController.dispose();
    _timeController.dispose();
    _passengersController.dispose();
    super.dispose();
  }

  String? _required(String? v) =>
      (v == null || v.trim().isEmpty) ? 'Campo obrigatório' : null;

  String? _passengersValidator(String? v) {
    final required = _required(v);
    if (required != null) return required;
    final n = int.tryParse(v!.trim());
    if (n == null || n < 1 || n > 8) return 'Informe de 1 a 8 passageiros';
    return null;
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date ?? now,
      firstDate: now,
      lastDate: now.add(const Duration(days: 365)),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _date = picked;
      _dateController.text = _formatDate(picked);
    });
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _time ?? TimeOfDay.now(),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _time = picked;
      _timeController.text = picked.format(context);
    });
  }

  // Usa as coordenadas conhecidas ou geocodifica o texto digitado.
  Future<LatLng?> _point(String text, PlaceItem fallback) async {
    if (text.trim() == fallback.name && fallback.latLng != null) {
      return fallback.latLng;
    }
    try {
      final found = await GeocodingService.search(text.trim());
      if (found.isNotEmpty) return found.first.latLng;
    } catch (_) {
      // Mantém as coordenadas anteriores, se houver.
    }
    return fallback.latLng;
  }

  // Toda carona registrada passa pelo motor central de cálculo.
  Future<double> _calcularPreco(int passageiros) async {
    try {
      final from =
          await _point(_originController.text, widget.origin);
      final to =
          await _point(_destinationController.text, widget.destination);
      if (from == null || to == null) return 0;

      final distanciaKm = await RouteService.distanceKm(from, to);
      return calcularCaronaUniDrive(
        distanciaKm: distanciaKm,
        precoCombustivel: precoCombustivelPadraoUniDrive,
        consumoKmLitro: 10,
        ocupantes: passageiros,
      ).valorPorPessoa;
    } catch (_) {
      return 0;
    }
  }

  DateTime get _departsAt => DateTime(
        _date!.year,
        _date!.month,
        _date!.day,
        _time!.hour,
        _time!.minute,
      );

  // Atualiza a data/hora da carona oferecida 
  Future<void> _reschedule() async {
    if (!_formKey.currentState!.validate()) return;
    if (_date == null || _time == null) return;

    final departsAt = _departsAt;
    if (!departsAt.isAfter(DateTime.now())) {
      _message('Escolha uma data e hora no futuro.');
      return;
    }

    setState(() => _saving = true);
    try {
      await _rides.rescheduleOffer(
        offer: widget.rideToReschedule!,
        departsAt: departsAt,
      );
      if (!mounted) return;

      await NotificationDialog.show(
        context,
        icon: Icons.check_circle_outline,
        iconColor: AppColors.colorGreen,
        title: 'Carona reagendada!',
        message: 'A data e o horário da sua carona foram atualizados.',
        actions: const [NotificationAction(label: 'OK')],
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        _message(e is StateError
            ? e.message
            : 'Não foi possível reagendar a carona.');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _register() async {
    if (!_formKey.currentState!.validate()) return;
    final origin = _originController.text.trim();
    final destination = _destinationController.text.trim();
    if (origin.isEmpty || destination.isEmpty) {
      _message('Informe a origem e o destino da carona.');
      return;
    }
    if (_date == null || _time == null) return;

    setState(() => _saving = true);
    try {
      final passageiros = int.parse(_passengersController.text.trim());
      final price = await _calcularPreco(passageiros);
      final departsAt = _departsAt;

      await _rides.createRequest(
        origin: origin,
        destination: destination,
        originLat: widget.origin.lat,
        originLng: widget.origin.lng,
        destinationLat: widget.destination.lat,
        destinationLng: widget.destination.lng,
        seats: passageiros,
        price: price,
        departsAt: departsAt,
      );
      if (!mounted) return;

      await NotificationDialog.show(
        context,
        icon: Icons.check_circle_outline,
        iconColor: AppColors.colorGreen,
        title: 'Solicitação registrada!',
        message: 'Sua solicitação de carona foi enviada.',
        actions: const [NotificationAction(label: 'OK')],
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        final msg = e is StateError
            ? (e.message)
            : 'Não foi possível registrar a solicitação.';
        _message(msg);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _message(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text(_isReschedule ? 'Reagendar carona' : 'Solicitar nova carona'),
        backgroundColor: AppColors.colorPrimary,
        foregroundColor: Colors.white,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // No reagendamento a rota é mantida (só exibida).
                InputSearchWhere.tile(
                  icon: Icons.my_location,
                  hint: _isReschedule ? widget.origin.name : 'De onde?',
                  editable: !_isReschedule,
                  controller: _originController,
                ),
                const SizedBox(height: 16),
                InputSearchWhere.tile(
                  icon: Icons.location_on,
                  hint: _isReschedule ? widget.destination.name : 'Para onde?',
                  editable: !_isReschedule,
                  controller: _destinationController,
                ),
                const SizedBox(height: 16),
                InputText(
                  controller: _dateController,
                  hintText: 'Data',
                  readOnly: true,
                  onTap: _pickDate,
                  validator: _required,
                ),
                const SizedBox(height: 16),
                InputText(
                  controller: _timeController,
                  hintText: 'Hora',
                  readOnly: true,
                  onTap: _pickTime,
                  validator: _required,
                ),
                if (!_isReschedule) ...[
                  const SizedBox(height: 16),
                  InputText(
                    controller: _passengersController,
                    hintText: 'Quantidade de passageiros',
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    validator: _passengersValidator,
                  ),
                ],
                const SizedBox(height: 24),
                WideButton(
                  label: _isReschedule
                      ? (_saving ? 'Salvando...' : 'Salvar')
                      : (_saving ? 'Registrando...' : 'Registrar'),
                  color: AppColors.colorPrimary,
                  centered: true,
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  onPressed: _saving
                      ? null
                      : (_isReschedule ? _reschedule : _register),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
