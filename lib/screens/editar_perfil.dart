import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../components/button/wide_button.dart';
import '../components/inputs/input_date.dart';
import '../components/inputs/input_phone.dart';
import '../components/inputs/input_select.dart';
import '../components/inputs/input_text.dart';
import '../data/models/profile.dart';
import '../data/repositories/user_repository.dart';
import '../theme/app_colors.dart';

class EditarPerfil extends StatefulWidget {
  const EditarPerfil({super.key, required this.profile});

  final Profile profile;

  @override
  State<EditarPerfil> createState() => _EditarPerfilState();
}

class _EditarPerfilState extends State<EditarPerfil> {
  final _formKey = GlobalKey<FormState>();
  final _profiles = const ProfileRepository();

  late final TextEditingController _nameController;
  late final TextEditingController _emailController;
  late final TextEditingController _registrationController;
  late final TextEditingController _phoneController;
  late final TextEditingController _neighborhoodController;

  String _countryCode = '+55';
  String? _gender;
  DateTime? _birthDate;
  String? _shift;
  String? _campus;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final p = widget.profile;
    _nameController = TextEditingController(text: p.displayName ?? '');
    _emailController = TextEditingController(text: p.email ?? '');
    _registrationController = TextEditingController(text: p.registration ?? '');
    _phoneController = TextEditingController(text: p.phone ?? '');
    _neighborhoodController = TextEditingController(text: p.neighborhood ?? '');
    _countryCode = p.countryCode;
    _gender = p.gender;
    _birthDate = p.birthDate;
    _shift = p.shift;
    _campus = p.campus;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _registrationController.dispose();
    _phoneController.dispose();
    _neighborhoodController.dispose();
    super.dispose();
  }

  String? _required(String? v) =>
      (v == null || v.trim().isEmpty) ? 'Campo obrigatório' : null;

  Future<void> _save() async {
    if (_saving) return;
    if (!_formKey.currentState!.validate()) return;
    if (_birthDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Informe sua data de nascimento.')),
      );
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() => _saving = true);
    try {
      final updated = widget.profile.copyWith(
        displayName: _nameController.text.trim(),
        email: _emailController.text.trim(),
        registration: _registrationController.text.trim(),
        phone: _phoneController.text.trim(),
        countryCode: _countryCode,
        gender: _gender,
        birthDate: _birthDate,
        shift: _shift,
        campus: _campus,
        neighborhood: _neighborhoodController.text.trim(),
      );
      await _profiles.update(updated);
      if (!mounted) return;
      Navigator.of(context).pop(updated);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Não foi possível salvar. Tente novamente.')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.colorWhite,
      appBar: AppBar(
        backgroundColor: AppColors.colorWhite,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.text),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: Text(
          'Editar perfil',
          style: GoogleFonts.montserrat(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: AppColors.colorSecondary,
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Dados pessoais',
                style: GoogleFonts.montserrat(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppColors.subtitle,
                ),
              ),
              const SizedBox(height: 10),
              InputText(
                controller: _nameController,
                hintText: 'Nome e sobrenome',
                keyboardType: TextInputType.name,
                validator: _required,
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: InputSelect(
                      hintText: 'Gênero',
                      value: _gender,
                      items: const ['Feminino', 'Masculino', 'Outro'],
                      onChanged: (v) => setState(() => _gender = v),
                      validator: _required,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: InputDate(
                      initialDate: _birthDate,
                      onChanged: (d) => _birthDate = d,
                      validator: _required,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              InputPhone(
                controller: _phoneController,
                countryCode: _countryCode,
                onCountryChanged: (v) {
                  if (v != null) setState(() => _countryCode = v);
                },
              ),
              const SizedBox(height: 12),
              InputText(
                controller: _neighborhoodController,
                hintText: 'Bairro',
              ),
              const SizedBox(height: 20),
              Text(
                'Dados institucionais',
                style: GoogleFonts.montserrat(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppColors.subtitle,
                ),
              ),
              const SizedBox(height: 10),
              InputText(
                controller: _emailController,
                hintText: 'E-mail institucional',
                keyboardType: TextInputType.emailAddress,
                validator: _required,
              ),
              const SizedBox(height: 12),
              InputText(
                controller: _registrationController,
                hintText: 'Matrícula',
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                validator: _required,
              ),
              const SizedBox(height: 12),
              InputSelect(
                hintText: 'Turno',
                value: _shift,
                items: const ['Matutino', 'Vespertino', 'Noturno'],
                onChanged: (v) => setState(() => _shift = v),
                validator: _required,
              ),
              const SizedBox(height: 12),
              InputSelect(
                hintText: 'Campus',
                value: _campus,
                items: const ['Ceilândia', 'ESCS', 'Lago Norte'],
                onChanged: (v) => setState(() => _campus = v),
                validator: _required,
              ),
              const SizedBox(height: 24),
              WideButton(
                label: _saving ? 'Salvando...' : 'Salvar',
                color: AppColors.colorPrimary,
                centered: true,
                fontSize: 18,
                fontWeight: FontWeight.w500,
                onPressed: _saving ? null : _save,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
