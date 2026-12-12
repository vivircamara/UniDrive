import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../components/inputs/input_select.dart';
import '../components/inputs/input_text.dart';
import '../components/button/wide_button.dart';
import '../data/models/vehicle.dart';
import '../data/repositories/vehicle_repository.dart';
import '../theme/app_colors.dart';


class RegistrarVeiculo extends StatefulWidget {
  const RegistrarVeiculo({super.key});

  @override
  State<RegistrarVeiculo> createState() => _RegistrarVeiculoState();
}

class _RegistrarVeiculoState extends State<RegistrarVeiculo> {
  static const _background = Color(0xFFF6F8FA);

  static const _types = ['Carro', 'Moto', 'Suv', 'Pickup', 'Van', 'Outro'];

  final _vehicles = const VehicleRepository();
  final _formKey = GlobalKey<FormState>();
  final _brandController = TextEditingController();
  final _modelController = TextEditingController();
  final _colorController = TextEditingController();
  final _yearController = TextEditingController();
  final _plateController = TextEditingController();
  final _capacityController = TextEditingController();
  final _consumptionController = TextEditingController();

  String? _type = 'Carro';
  Vehicle? _existing; // veículo já cadastrado (null = cadastro novo)
  bool _loading = true;
  bool _editing = true; // false = somente leitura
  bool _saving = false;
  int _formVersion = 0; // recria o seletor quando os dados são recarregados

  bool get _hasVehicle => _existing != null;
  bool get _locked => _hasVehicle && !_editing;

  // Garante que o tipo salvo apareça mesmo que não esteja na lista padrão.
  List<String> get _typeItems => [
        ..._types,
        if (_type != null && !_types.contains(_type)) _type!,
      ];

  @override
  void initState() {
    super.initState();
    _loadVehicle();
  }

  @override
  void dispose() {
    _brandController.dispose();
    _modelController.dispose();
    _colorController.dispose();
    _yearController.dispose();
    _plateController.dispose();
    _capacityController.dispose();
    _consumptionController.dispose();
    super.dispose();
  }

 
  // Verifica se o usuário já tem veículo cadastrado.
  Future<void> _loadVehicle() async {
    try {
      final vehicle = await _vehicles.findByCurrentUser();
      if (!mounted) return;
      if (vehicle != null) {
        _fill(vehicle);
        _existing = vehicle;
        _editing = false;
      }
    } catch (_) {
      _showMessage('Não foi possível carregar os dados do veículo.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _fill(Vehicle v) {
    _type = v.type;
    _brandController.text = v.brand;
    _modelController.text = v.model;
    _colorController.text = v.color;
    _yearController.text = '${v.year}';
    _plateController.text = v.plate;
    _capacityController.text = '${v.capacity}';
    _consumptionController.text = v.consumption.toString().replaceAll('.', ',');
    _formVersion++;
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    FocusScope.of(context).unfocus();
    setState(() => _saving = true);
    try {
      final vehicle = Vehicle(
        id: _existing?.id,
        userId: _vehicles.currentUserId,
        type: _type!,
        brand: _brandController.text.trim(),
        model: _modelController.text.trim(),
        color: _colorController.text.trim(),
        year: int.parse(_yearController.text.trim()),
        plate: _plateController.text.trim(),
        capacity: int.parse(_capacityController.text.trim()),
        consumption: double.parse(
          _consumptionController.text.trim().replaceAll(',', '.'),
        ),
      );

      await _vehicles.save(vehicle);
      if (!mounted) return;

      if (_hasVehicle) {
        // Edição: volta ao modo somente leitura.
        setState(() {
          _existing = vehicle;
          _editing = false;
        });
        _showMessage('Veículo atualizado.');
      } else {
        // Primeiro cadastro: fecha a tela (true = houve cadastro).
        Navigator.of(context).pop(true);
      }
    } catch (_) {
      _showMessage('Não foi possível salvar o veículo.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _cancelEdit() {
    FocusScope.of(context).unfocus();
    _formKey.currentState?.reset(); // limpa mensagens de erro
    setState(() {
      _fill(_existing!); // restaura os dados salvos
      _editing = false;
    });
  }

  void _onAddPhoto() {
    _showMessage('No momento não é possível fazer upload da foto do veículo.');
  }

  void _showMessage(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  //  Validações

  String? _required(String? v) =>
      (v == null || v.trim().isEmpty) ? 'Campo obrigatório' : null;

  String? _year(String? v) {
    final value = v?.trim() ?? '';
    if (value.isEmpty) return 'Campo obrigatório';
    final year = int.tryParse(value);
    if (year == null ||
        value.length != 4 ||
        year < 1950 ||
        year > DateTime.now().year + 1) {
      return 'Informe um ano válido';
    }
    return null;
  }

  String? _seats(String? v) {
    final value = v?.trim() ?? '';
    if (value.isEmpty) return 'Campo obrigatório';
    final seats = int.tryParse(value);
    return (seats == null || seats < 1) ? 'Informe um número válido' : null;
  }

  String? _decimal(String? v) {
    final value = (v?.trim() ?? '').replaceAll(',', '.');
    if (value.isEmpty) return 'Campo obrigatório';
    final number = double.tryParse(value);
    return (number == null || number <= 0) ? 'Informe um número válido' : null;
  }


  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        backgroundColor: _background,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.black),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: const Text(
          'Cadastro de veículo',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w600,
            color: Colors.black,
          ),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _ReadOnlyGate(
                      locked: _locked,
                      child: Column(
                        children: [
                          _LabeledField(
                            label: 'Tipo de veículo',
                            background: _background,
                            child: InputSelect(
                              key: ValueKey('type-$_formVersion'),
                              hintText: 'Tipo de veículo',
                              value: _type,
                              items: _typeItems,
                              onChanged: (v) => setState(() => _type = v),
                              validator: _required,
                            ),
                          ),
                          const SizedBox(height: 16),
                          InputText(
                            controller: _brandController,
                            hintText: 'Marca',
                            validator: _required,
                          ),
                          const SizedBox(height: 16),
                          InputText(
                            controller: _modelController,
                            hintText: 'Modelo',
                            validator: _required,
                          ),
                          const SizedBox(height: 16),
                          InputText(
                            controller: _colorController,
                            hintText: 'Cor',
                            validator: _required,
                          ),
                          const SizedBox(height: 16),
                          InputText(
                            controller: _yearController,
                            hintText: 'Ano',
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(4),
                            ],
                            validator: _year,
                          ),
                          const SizedBox(height: 16),
                          InputText(
                            controller: _plateController,
                            hintText: 'Placa',
                            validator: _required,
                          ),
                          const SizedBox(height: 16),
                          InputText(
                            controller: _capacityController,
                            hintText: 'Capacidade (assentos disponíveis)',
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(2),
                            ],
                            validator: _seats,
                          ),
                          const SizedBox(height: 16),
                          InputText(
                            controller: _consumptionController,
                            hintText: 'Consumo médio (km/L)',
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(
                                RegExp(r'[0-9.,]'),
                              ),
                            ],
                            validator: _decimal,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Foto do veículo (upload ainda indisponível)
                    SizedBox(
                      height: 48,
                      child: OutlinedButton.icon(
                        onPressed: _onAddPhoto,
                        icon: const Icon(Icons.photo_camera_outlined, size: 20),
                        label: const Text(
                          'Adicionar foto do veículo',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.colorPrimary,
                          backgroundColor: Colors.white,
                          side: const BorderSide(
                            color: AppColors.colorPrimary,
                            width: 1.2,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Botões: Editar (somente leitura) ou Salvar (edição)
                    if (_locked)
                      WideButton(
                        label: 'Editar dados',
                        color: AppColors.colorSecondary,
                        centered: true,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        onPressed: () => setState(() => _editing = true),
                      )
                    else ...[
                      WideButton(
                        label: _saving ? 'Salvando...' : 'Salvar',
                        color: AppColors.colorPrimary,
                        centered: true,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        onPressed: _saving ? null : _save,
                      ),
                      if (_hasVehicle) ...[
                        const SizedBox(height: 12),
                        SizedBox(
                          height: 48,
                          child: TextButton(
                            onPressed: _saving ? null : _cancelEdit,
                            child: const Text(
                              'Cancelar edição',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ],
                ),
              ),
            ),
    );
  }
}

// Bloqueia toque e foco dos campos (somente leitura) 
class _ReadOnlyGate extends StatelessWidget {
  const _ReadOnlyGate({required this.locked, required this.child});

  final bool locked;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      ignoring: locked,
      child: ExcludeFocus(
        excluding: locked,
        child: AnimatedOpacity(
          opacity: locked ? 0.8 : 1,
          duration: const Duration(milliseconds: 200),
          child: child,
        ),
      ),
    );
  }
}

// Coloca um rótulo pequeno sobre a borda superior do campo
class _LabeledField extends StatelessWidget {
  const _LabeledField({
    required this.label,
    required this.background,
    required this.child,
  });

  final String label;
  final Color background;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        child,
        Positioned(
          left: 14,
          top: -9,
          child: Container(
            color: background,
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              label,
              style: const TextStyle(fontSize: 12, color: Color(0xFF6B7280)),
            ),
          ),
        ),
      ],
    );
  }
}