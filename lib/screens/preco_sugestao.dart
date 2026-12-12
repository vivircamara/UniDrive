import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:latlong2/latlong.dart';

import '../components/app_overlay.dart';
import '../components/button/wide_button.dart';
import '../components/image_car_register.dart';
import '../components/map_overlay.dart';
import '../core/calculos/calculo_carona.dart';
import '../models/ride_models.dart';
import '../service/geocoding_service.dart';
import '../service/route_service.dart';
import '../theme/app_colors.dart';

/// Tela de sugestão de preço
class PriceSuggestionScreen extends StatefulWidget {
  const PriceSuggestionScreen({
    super.key,
    required this.origin,
    required this.destination,
    this.passengers = 1,
    this.vehicleType = 'Carro',
    this.consumoKmLitro = 10,
    this.precoCombustivel = precoCombustivelPadraoUniDrive,
    this.resultado,
  });

  final PlaceItem origin;
  final PlaceItem destination;
  final int passengers;
  final String vehicleType;
  final double consumoKmLitro;
  final double precoCombustivel;

  
  final ResultadoCalculoCarona? resultado;

  @override
  State<PriceSuggestionScreen> createState() => _PriceSuggestionScreenState();
}

class _PriceSuggestionScreenState extends State<PriceSuggestionScreen> {
  late int _passengers;
  ResultadoCalculoCarona? _resultado;
  String? _error;
  bool _loading = true;

  final _priceController = TextEditingController();
  final _priceFocus = FocusNode();

  // Menor valor permitido (o preço sugerido pelo motor).
  double _minPrice = 0;

  // true quando o usuário digitou um valor acima do mínimo.
  bool _priceWasAdjusted = false;

  @override
  void initState() {
    super.initState();
    _passengers = widget.passengers;
    
    _loadSuggestion();
  }

  @override
  void dispose() {
    _priceController.dispose();
    _priceFocus.dispose();
    super.dispose();
  }

  // ---- Formatação -------------------------------------------------------

  String _fmt(double v) => v.toStringAsFixed(2).replaceAll('.', ',');

  String _fmtNum(double v) => v
      .toStringAsFixed(2)
      .replaceAll('.', ',')
      .replaceAll(RegExp(r'0+$'), '')
      .replaceAll(RegExp(r',$'), '');

  double? get _currentPrice =>
      double.tryParse(_priceController.text.trim().replaceAll(',', '.'));

  double _roundCents(double v) => double.parse(v.toStringAsFixed(2));

  double get _precoSugerido =>
      _roundCents(_resultado?.valorPorPessoa ?? 0);

  /// Salvar só é permitido quando o preço mínimo informado é >= ao sugerido.
  bool get _canSave {
    final price = _currentPrice;
    return !_loading &&
        _resultado != null &&
        price != null &&
        price >= _precoSugerido;
  }


  Future<void> _loadSuggestion() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final resultado = widget.resultado ?? await _calcularAutomaticamente();
      _applyResult(resultado, resetPrice: true);
    } catch (_) {
      _error =
          'Não foi possível calcular o preço. Verifique sua conexão e tente novamente.';
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  // Distância real da viagem + motor central.
  Future<ResultadoCalculoCarona> _calcularAutomaticamente() async {
    final from = await _resolve(widget.origin);
    final to = await _resolve(widget.destination);
    final distanciaKm = await RouteService.distanceKm(from, to);

    return calcularCaronaUniDrive(
      distanciaKm: distanciaKm,
      precoCombustivel: widget.precoCombustivel,
      consumoKmLitro: widget.consumoKmLitro,
      ocupantes: _passengers,
    );
  }

  Future<LatLng> _resolve(PlaceItem place) async {
    final point = place.latLng;
    if (point != null) return point;

    final found = await GeocodingService.search(
      place.address.isEmpty ? place.name : place.address,
    );
    final resolved = found.isEmpty ? null : found.first.latLng;
    if (resolved == null) {
      throw Exception('Não foi possível localizar ${place.name}');
    }
    return resolved;
  }

  void _applyResult(
    ResultadoCalculoCarona resultado, {
    required bool resetPrice,
  }) {
    _resultado = resultado;
    _minPrice = _roundCents(resultado.valorPorPessoa);

    if (resetPrice ||
        !_priceWasAdjusted ||
        (_currentPrice ?? 0) < _minPrice) {
      _priceController.text = _fmt(_minPrice);
      _priceWasAdjusted = false;
    }
  }

  // Atualização em tempo real ao remover/adicionar passageiros.
  void _changePassengers(int value) {
    if (value == _passengers || _resultado == null) return;

    setState(() => _passengers = value);
    final recalculado = calcularCaronaUniDrive(
      distanciaKm: _resultado!.distanciaKm,
      precoCombustivel: widget.precoCombustivel,
      consumoKmLitro: widget.consumoKmLitro,
      ocupantes: value,
    );
    _applyResult(recalculado, resetPrice: false);
    setState(() {});
  }

  // Salvar sugestão de preço
  void _save() {
    final price = _currentPrice;
    if (!_canSave || price == null) return;

    FocusScope.of(context).unfocus();
    Navigator.of(context).pop(
      SugestaoCaronaSelecionada(
        resultado: _resultado!,
        precoPorPassageiro: price,
        ocupantes: _passengers,
      ),
    );
  }


  @override
  Widget build(BuildContext context) {
    return MapOverlay(
      center: widget.origin.latLng ?? widget.destination.latLng,
      userLocation: widget.origin.latLng,
      overlay: AppOverlay(
        title: 'Sugestão de preço',
        buttons: [
          WideButton(
            label: 'Salvar',
            color: AppColors.colorPrimary,
            centered: true,
            fontSize: 18,
            fontWeight: FontWeight.w500,
            onPressed: _canSave ? _save : null,
          ),
        ],
        child: _buildChild(),
      ),
    );
  }

  Widget _buildChild() {
    if (_loading) {
      return const SizedBox(
        height: 140,
        child: Center(child: CircularProgressIndicator()),
      );
    }

    if (_error != null || _resultado == null) {
      return Column(
        children: [
          const Icon(Icons.error_outline, size: 40, color: AppColors.colorRed),
          const SizedBox(height: 12),
          Text(_error ?? 'Não foi possível calcular o preço.',
              textAlign: TextAlign.center),
          const SizedBox(height: 12),
          TextButton(
            onPressed: _loadSuggestion,
            child: const Text('Tentar novamente'),
          ),
        ],
      );
    }

    return _buildDetails(_resultado!);
  }

  Widget _buildDetails(ResultadoCalculoCarona r) {
    final small = GoogleFonts.montserrat(
      fontSize: 12,
      color: AppColors.subtitle,
    );
    final strong = GoogleFonts.montserrat(
      fontSize: 14,
      fontWeight: FontWeight.w600,
      color: AppColors.text,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 76,
              height: 76,
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.colorTerciary,
                borderRadius: BorderRadius.circular(8),
              ),
              child: ImageCarRegister(
                'assets/imagens/carIcon.png',
                fit: BoxFit.contain,
                fallback: const Icon(Icons.directions_car, color: Colors.white),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Tipo do veículo', style: small),
                  Text(widget.vehicleType, style: strong),
                  const SizedBox(height: 4),
                  Text('Consumo: ${_fmtNum(widget.consumoKmLitro)} km/L',
                      style: small),
                  Text('Preço do combustível: ${formatBRL(widget.precoCombustivel)}',
                      style: small),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _detailRow('Distância', '${_fmtNum(r.distanciaKm)} km', strong),
        _detailRow(
            'Combustível consumido', '${_fmtNum(r.litrosConsumidos)} L', strong),
        _detailRow('Custo do combustível', formatBRL(r.custoCombustivel), strong),
        _detailRow('Custo de desgaste', formatBRL(r.custoDesgaste), strong),
        _detailRow('Custo total', formatBRL(r.custoTotal), strong),
        const Divider(height: 24),
        _detailRow('Preço sugerido', formatBRL(_precoSugerido), strong),
        const SizedBox(height: 8),
        _passengerRow(),
        const SizedBox(height: 12),
        _buildPriceInput(),
        const SizedBox(height: 8),
        Text('Valor por passageiro: ${formatBRL(r.valorPorPessoa)}',
            style: GoogleFonts.montserrat(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.colorPrimary,
            )),
      ],
    );
  }


  Widget _passengerRow() {
    final labelStyle = GoogleFonts.montserrat(
      fontSize: 14,
      fontWeight: FontWeight.w600,
      color: AppColors.text,
    );

    return Row(
      children: [
        Text('Passageiros', style: labelStyle),
        const Spacer(),
        IconButton(
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints.tightFor(width: 28, height: 28),
          icon: const Icon(Icons.remove, size: 20),
          color: AppColors.text,
          onPressed: _passengers > 1
              ? () => _changePassengers(_passengers - 1)
              : null,
        ),
        const SizedBox(width: 8),
        Text('$_passengers', style: labelStyle),
        const SizedBox(width: 8),
        IconButton(
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints.tightFor(width: 28, height: 28),
          icon: const Icon(Icons.add, size: 20),
          color: AppColors.text,
          onPressed: _passengers < 8
              ? () => _changePassengers(_passengers + 1)
              : null,
        ),
      ],
    );
  }

  Widget _detailRow(String label, String value, TextStyle style) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: style),
          Text(value, style: style),
        ],
      ),
    );
  }

  Widget _buildPriceInput() {
    final invalid = !_canSave;
    final borderColor = invalid ? AppColors.colorRed : AppColors.colorPrimary;
    final textStyle = GoogleFonts.montserrat(
      fontSize: 16,
      fontWeight: FontWeight.w500,
      color: AppColors.text,
    );
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide: BorderSide(color: borderColor),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Preço mínimo por passageiro',
          style: GoogleFonts.montserrat(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppColors.colorPrimary,
          ),
        ),
        const SizedBox(height: 4),
        TextField(
          controller: _priceController,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [
            FilteringTextInputFormatter.allow(
              RegExp(r'^\d{0,4}([.,]\d{0,2})?'),
            ),
          ],
          style: textStyle,
          onChanged: (_) {
            _priceWasAdjusted = true;
            setState(() {});
          },
          decoration: InputDecoration(
            isDense: true,
            prefixText: 'R\$ ',
            prefixStyle: textStyle,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            enabledBorder: border,
            focusedBorder: border,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          invalid
              ? 'Informe um valor maior ou igual a ${formatBRL(_precoSugerido)}.'
              : 'Sugerido: ${formatBRL(_precoSugerido)}',
          style: GoogleFonts.montserrat(
            fontSize: 10,
            color: invalid ? AppColors.colorRed : AppColors.subtitle,
          ),
        ),
      ],
    );
  }
}
