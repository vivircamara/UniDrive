import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:latlong2/latlong.dart';

import '../../components/button/wide_button.dart';
import '../../components/inputs/input_search_where.dart';
import '../../components/inputs/input_text.dart';
import '../../core/calculos/calculo_carona.dart';
import '../../data/models/vehicle.dart';
import '../../data/repositories/ride_repository.dart';
import '../../data/repositories/vehicle_repository.dart';
import '../../models/ride_models.dart';
import '../../service/geocoding_service.dart';
import '../../service/route_service.dart';
import '../../service/veiculo_service.dart';
import '../../theme/app_colors.dart';
import '../place_search.dart';
import '../preco_sugestao.dart';
import '../registrar_veiculo.dart';


// Verifica se o usuário tem veículo cadastrado:
//  - sim:formulário "Oferecer Carona"
//  - não: aviso para cadastrar o veículo
class CaronaSheet extends StatefulWidget {
  final VehicleService service;

  const CaronaSheet({super.key, this.service = const VehicleService()});

  @override
  State<CaronaSheet> createState() => _CaronaSheetState();
}

class _CaronaSheetState extends State<CaronaSheet> {
  late final Future<bool> _hasVehicle = widget.service.hasRegisteredVehicle();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: Colors.white,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
        child: FutureBuilder<bool>(
          future: _hasVehicle,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const SizedBox(
                height: 120,
                child: Center(child: CircularProgressIndicator()),
              );
            }
            return snapshot.data == true
                ? const _OfferRideForm()
                : _NoVehicleNotice(
                    onConfigure: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const RegistrarVeiculo(),
                        ),
                      );
                    },
                  );
          },
        ),
      ),
    );
  }
}

class _OfferRideForm extends StatefulWidget {
  const _OfferRideForm();

  @override
  State<_OfferRideForm> createState() => _OfferRideFormState();
}

class _OfferRideFormState extends State<_OfferRideForm> {
  final _formKey = GlobalKey<FormState>();
  final _vehicles = const VehicleRepository();
  final _rides = const RideRepository();

  final _dateController = TextEditingController();
  final _timeController = TextEditingController();
  final _seatsController = TextEditingController(text: '1');

  PlaceItem? _origin;
  PlaceItem? _destination;
  DateTime? _date;
  TimeOfDay? _time;
  Vehicle? _vehicle;
  SugestaoCaronaSelecionada? _suggestion;
  bool _calculating = false;
  bool _creating = false;

  @override
  void initState() {
    super.initState();
    _loadVehicle();
  }

  @override
  void dispose() {
    _dateController.dispose();
    _timeController.dispose();
    _seatsController.dispose();
    super.dispose();
  }

  Future<void> _loadVehicle() async {
    try {
      final list = await _vehicles.listMine();
      if (!mounted) return;
      setState(() => _vehicle = list.isEmpty ? null : list.first);
    } catch (_) {
      // Sem veículo carregado, usa valores padrão para o cálculo.
    }
  }

  // Abre a tela de busca 
  Future<void> _pick({required bool isOrigin}) async {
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
      // Origem e destino diferentes invalidam o preço calculado
      _clearCalculation();
    });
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
      _dateController.text =
          '${picked.day.toString().padLeft(2, '0')}/'
          '${picked.month.toString().padLeft(2, '0')}/'
          '${picked.year}';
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

  void _clearCalculation() {
    _suggestion = null;
  }

  String? _required(String? v) =>
      (v == null || v.trim().isEmpty) ? 'Campo obrigatório' : null;

  String? _seatsValidator(String? v) {
    final required = _required(v);
    if (required != null) return required;
    final seats = int.tryParse(v!.trim());
    if (seats == null || seats < 1 || seats > 8) {
      return 'Informe de 1 a 8 vagas';
    }
    return null;
  }

  int get _seats => int.tryParse(_seatsController.text.trim()) ?? 1;

  // Converte o local escolhido em coordenadas (GPS ou geocodificação).
  Future<LatLng> _point(PlaceItem place) async {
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

  // Toda carona passa obrigatoriamente pelo motor central de cálculo.
  Future<void> _calculatePrice() async {
    if (!_formKey.currentState!.validate()) return;
    if (_origin == null || _destination == null) {
      _message('Escolha a origem e o destino da carona.');
      return;
    }

    setState(() => _calculating = true);
    try {
      final from = await _point(_origin!);
      final to = await _point(_destination!);
      // provedor de rotas
      final distanciaKm = await RouteService.distanceKm(from, to);

      final consumo = _vehicle?.consumption ?? 10;
      final preco = precoCombustivelPadraoUniDrive;
      final resultado = calcularCaronaUniDrive(
        distanciaKm: distanciaKm,
        precoCombustivel: preco,
        consumoKmLitro: consumo,
        ocupantes: _seats,
      );

      if (!mounted) return;
      final sugestao = await Navigator.push<SugestaoCaronaSelecionada>(
        context,
        MaterialPageRoute(
          builder: (_) => PriceSuggestionScreen(
            origin: _origin!,
            destination: _destination!,
            passengers: _seats,
            vehicleType: _vehicle?.type ?? 'Carro',
            consumoKmLitro: consumo,
            precoCombustivel: preco,
            resultado: resultado,
          ),
        ),
      );
      if (sugestao == null || !mounted) return;

      setState(() {
        _suggestion = sugestao;
        _seatsController.text = '${sugestao.ocupantes}';
      });
    } catch (_) {
      if (mounted) _message('Não foi possível calcular o preço sugerido.');
    } finally {
      if (mounted) setState(() => _calculating = false);
    }
  }

  Future<void> _createRide() async {
    if (!_formKey.currentState!.validate()) return;
    final sugestao = _suggestion;
    if (sugestao == null || _date == null || _time == null) return;
    if (_origin == null || _destination == null) {
      _message('Escolha a origem e o destino da carona.');
      return;
    }

    setState(() => _creating = true);
    try {
      final departsAt = DateTime(
        _date!.year,
        _date!.month,
        _date!.day,
        _time!.hour,
        _time!.minute,
      );
      await _rides.createOffer(
        origin: _origin!.name,
        destination: _destination!.name,
        originLat: _origin!.lat,
        originLng: _origin!.lng,
        destinationLat: _destination!.lat,
        destinationLng: _destination!.lng,
        seats: sugestao.ocupantes,
        price: sugestao.precoPorPassageiro,
        departsAt: departsAt,
      );
      if (!mounted) return;
      _message('Carona criada com sucesso!');
      _resetForm();
    } catch (_) {
      if (mounted) _message('Não foi possível criar a carona.');
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  void _resetForm() {
    setState(() {
      _origin = null;
      _destination = null;
      _date = null;
      _time = null;
      _dateController.clear();
      _timeController.clear();
      _seatsController.text = '1';
      _clearCalculation();
    });
  }

  void _message(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Oferecer Carona',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: AppColors.colorSecondary,
            ),
          ),
          const SizedBox(height: 16),
          InputSearchWhere(
            leading: const Icon(Icons.my_location, color: AppColors.colorPrimary),
            hint: _origin?.name ?? 'De onde?',
            onTap: () => _pick(isOrigin: true),
          ),
          const SizedBox(height: 16),
          InputSearchWhere(
            leading: const Icon(Icons.location_on, color: AppColors.colorPrimary),
            hint: _destination?.name ?? 'Para onde?',
            onTap: () => _pick(isOrigin: false),
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: InputText(
                  controller: _dateController,
                 
                  hintText: 'Data',
                  readOnly: true,
                  onTap: _pickDate,
                  validator: _required,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: InputText(
                  controller: _timeController,
                 
                  hintText: 'Hora',
                  readOnly: true,
                  onTap: _pickTime,
                  validator: _required,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: InputText(
                  controller: _seatsController,
                
                  hintText: 'Vagas disponíveis',
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  validator: _seatsValidator,
                  onChanged: (_) {
                    if (_suggestion != null) {
                      setState(_clearCalculation);
                    }
                  },
                ),
              ),
             
            ],
          ),
          if (_suggestion != null) ...[
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.colorTerciary,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Valor total da carona: '
                    '${formatBRL(_suggestion!.resultado.custoTotal)}',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.text,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Preço por passageiro: '
                    '${formatBRL(_suggestion!.precoPorPassageiro)}',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.colorPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 8),
          Text(
            'O preço é calculado automaticamente a partir da distância real.',
            style: TextStyle(fontSize: 12, color: AppColors.subtitle),
          ),
          const SizedBox(height: 20),
          WideButton(
            label: _calculating ? 'Calculando...' : 'Calcular preço sugerido',
            color: AppColors.colorSecondary,
            centered: true,
            fontSize: 16,
            fontWeight: FontWeight.w600,
            onPressed: _calculating || _creating ? null : _calculatePrice,
          ),
          const SizedBox(height: 12),
          WideButton(
            label: _creating ? 'Criando...' : 'Criar carona',
            color: AppColors.colorPrimary,
            centered: true,
            fontSize: 16,
            fontWeight: FontWeight.w600,
            // Só habilita btn depois que o preço sugerido foi calculado e salvo.
            onPressed: (_suggestion == null || _calculating || _creating)
                ? null
                : _createRide,
          ),
        ],
      ),
    );
  }
}

//classe para usuario sem veiculo cadastrado
class _NoVehicleNotice extends StatelessWidget {
  const _NoVehicleNotice({required this.onConfigure});

  final VoidCallback onConfigure;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text('Você não tem cadastro',
            style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: AppColors.colorSecondary)),
        const SizedBox(height: 20),
        InkWell(
          onTap: onConfigure,
          child: Row(
            children: [
              const Icon(Icons.warning_rounded,
                  size: 64, color: AppColors.colorPrimary),
              const SizedBox(width: 16),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Configurar Veiculo', style: TextStyle(fontSize: 22)),
                    Text('Faça o cadastro do seu veículo',
                        style: TextStyle(
                            fontSize: 14, color: AppColors.subtitle)),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: AppColors.colorSecondary),
            ],
          ),
        ),
      ],
    );
  }
}
