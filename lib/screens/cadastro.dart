import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../theme/app_colors.dart';
import '../components/inputs/input_text.dart';
import '../components/inputs/input_select.dart';
import '../components/inputs/input_password.dart';
import '../components/inputs/input_date.dart';
import '../components/button/primary_button.dart';
import '../features/auth/auth_scope.dart';

class Cadastro extends StatefulWidget {
  const Cadastro({super.key});

  @override
  State<Cadastro> createState() => _CadastroState();
}

class _CadastroState extends State<Cadastro> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _registrationController = TextEditingController();
  final _passwordController = TextEditingController();
  final _campusNameController = TextEditingController();

  String? _shift;
  String? _gender;
  String? _campus;
  DateTime? _birthDate;
  bool _isLoading = false;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _registrationController.dispose();
    _passwordController.dispose();
    _campusNameController.dispose();
    super.dispose();
  }

  String? _required(String? v) =>
      (v == null || v.trim().isEmpty) ? 'Campo obrigatório' : null;

  Future<void> _submit() async {
    if (_isLoading || !_formKey.currentState!.validate()) {
      return;
    }
    if (_birthDate == null) {
      _showMessage('Informe sua data de nascimento.');
      return;
    }

    final auth = AuthScope.of(context);
    auth.clearError();
    setState(() => _isLoading = true);

    final ok = await auth.signUp(
      email: _emailController.text.trim(),
      password: _passwordController.text,
      metadata: {
        'display_name': _nameController.text.trim(),
        'registration': _registrationController.text.trim(),
        'shift': _shift,
        'gender': _gender,
        'birth_date': _birthDate!.toIso8601String(),
        'campus': _campus,
        'neighborhood': _campusNameController.text.trim(),
      },
    );

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (ok) {
      if (auth.isAuthenticated) {
        Navigator.pushNamedAndRemoveUntil(context, '/home', (route) => false);
      } else {
        _showMessage(
          'Cadastro realizado! Confirme seu e-mail para entrar.',
        );
      }
    } else {
      _showMessage(auth.errorMessage ?? 'Não foi possível criar a conta.');
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.colorWhite,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 15),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [

                // Logo
                Center(
                  child: Image.asset(
                    'assets/imagens/logo.png',
                    width: 108,
                    height: 108,
                  ),
                ),

                // Títulos
                Padding(
                  padding: const EdgeInsets.only(left: 5, top: 20, bottom:10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Fazer Cadastro',
                        style: GoogleFonts.montserrat(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          color: AppColors.colorSecondary,
                        ),
                      ),
                      Text(
                        'Rápido, seguro e fácil',
                        style: GoogleFonts.montserrat(
                          fontSize: 16,
                          fontWeight: FontWeight.w400,
                          color: AppColors.subtitle,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Dados pessoais
                Text(
                  'Dados Pessoais',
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
                    const SizedBox(width: 15),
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
                InputText(
                  controller: _campusNameController,
                  hintText: 'Bairro',
                ),
                const SizedBox(height: 20),

                // Dados institucionais
                Text(
                  'Dados Institucionais',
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
                const SizedBox(height: 20),

                // Criar senha
                Text(
                  'Criar Senha',
                  style: GoogleFonts.montserrat(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.subtitle,
                  ),
                ),
                const SizedBox(height: 10),
                InputPassword(
                  controller: _passwordController,
                  validator: _required,
                ),
                const SizedBox(height: 28),
                Center(
                  child: PrimaryButton(
                    label: 'Criar Conta',
                    isLoading: _isLoading,
                    onPressed: _isLoading ? null : _submit,
                  ),
                ),
                // PrimaryButton(label: 'Criar Conta', onPressed: _submit),
                const SizedBox(height: 40),

                // Rodapé
                Center(
                  child: GestureDetector(
                    onTap: () => Navigator.pushNamed(context, '/login'),
                    child: Text.rich(
                      TextSpan(
                        text: 'Já tem uma conta? ',
                        style: GoogleFonts.montserrat(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: AppColors.subtitle,
                        ),
                        children: [
                          TextSpan(
                            text: 'Entrar',
                            style: GoogleFonts.montserrat(
                              fontWeight: FontWeight.w700,
                              color: AppColors.colorSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }
}