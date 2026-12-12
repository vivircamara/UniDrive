import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../components/button/wide_button.dart';
import '../components/profile_avatar.dart';
import '../data/models/profile.dart';
import '../data/repositories/ride_repository.dart';
import '../data/repositories/user_repository.dart';
import '../features/auth/auth_scope.dart';
import '../screens/adminDashboard.dart';
import '../theme/app_colors.dart';
import 'editar_perfil.dart';
import 'registrar_veiculo.dart';

class Conta extends StatefulWidget {
  const Conta({super.key});

  @override
  State<Conta> createState() => _ContaState();
}

class _ContaState extends State<Conta> {
  final ProfileRepository _profiles = const ProfileRepository();
  final RideRepository _rides = const RideRepository();

  Profile? _profile;
  String _name = '';
  bool _loading = true;
  String? _error;
  bool _isAdmin = false; // true só para usuários administradores

  // Contadores do histórico. Em caso de falha permanecem em 0 (silencioso).
  int _offered = 0;
  int _requested = 0;
  int _completed = 0;
  int _canceled = 0;

  @override
  void initState() {
    super.initState();
    _loadProfile();
    _loadStats();
  }

  // Conta as caronas do usuário por kind
  Future<void> _loadStats() async {
    try {
      final rides = await _rides.listMyRides();
      if (!mounted) return;
      setState(() {
        _offered = rides
            .where((r) => r.kind == 'offer' && r.status == 'open')
            .length;
        _requested = rides
            .where((r) => r.kind == 'request' && r.status == 'open')
            .length;
        _completed = rides.where((r) => r.status == 'completed').length;
        _canceled = rides.where((r) => r.status == 'canceled').length;
      });
    } catch (_) {
      // falha silenciosa, mantém zeros
    }
  }

  Future<void> _loadProfile() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final user = AuthScope.read(context).user;
      if (user == null) {
        if (!mounted) return;
        Navigator.pushNamedAndRemoveUntil(context, '/login', (_) => false);
        return;
      }

      final profile = await _profiles.getById(user.id);
      if (!mounted) return;

      _profile = profile;
      final metadataName = user.userMetadata?['display_name']?.toString();
      _name = (profile?.displayName?.trim().isNotEmpty ?? false)
          ? profile!.displayName!
          : (metadataName?.isNotEmpty ?? false)
          ? metadataName!
          : (user.email?.split('@').first ?? 'Usuário');
   
      final appMetadataRole = user.appMetadata['role']?.toString();
      _isAdmin =
          (profile?.isAdmin ?? false) ||
          (appMetadataRole?.trim().toLowerCase() == 'admin');

      setState(() {});
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Não foi possível carregar seus dados.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _openSettings() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.colorWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Configurações',
                  style: GoogleFonts.montserrat(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppColors.colorSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(
                    Icons.person_outline,
                    color: AppColors.colorPrimary,
                  ),
                  title: Text(
                    'Editar perfil',
                    style: GoogleFonts.montserrat(
                      fontWeight: FontWeight.w600,
                      color: AppColors.text,
                    ),
                  ),
                  subtitle: Text(
                    'Dados pessoais e institucionais',
                    style: GoogleFonts.montserrat(
                      fontSize: 12,
                      color: AppColors.subtitle,
                    ),
                  ),
                  onTap: () async {
                    Navigator.pop(sheetContext);
                    await _openEditProfile();
                  },
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(
                    Icons.directions_car_outlined,
                    color: AppColors.colorPrimary,
                  ),
                  title: Text(
                    'Meu veículo',
                    style: GoogleFonts.montserrat(
                      fontWeight: FontWeight.w600,
                      color: AppColors.text,
                    ),
                  ),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const RegistrarVeiculo(),
                      ),
                    );
                  },
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(
                    Icons.notifications_none_outlined,
                    color: AppColors.colorPrimary,
                  ),
                  title: Text(
                    'Notificações',
                    style: GoogleFonts.montserrat(
                      fontWeight: FontWeight.w600,
                      color: AppColors.text,
                    ),
                  ),
                  subtitle: Text(
                    'Preferências de alertas',
                    style: GoogleFonts.montserrat(
                      fontSize: 12,
                      color: AppColors.subtitle,
                    ),
                  ),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Função disponível em breve'),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _openEditProfile() async {
    final profile = _profile;
    if (profile == null) return;

    final updated = await Navigator.of(context).push<Profile>(
      MaterialPageRoute(builder: (_) => EditarPerfil(profile: profile)),
    );

    if (!mounted || updated == null) return;
    setState(() {
      _profile = updated;
      _name = (updated.displayName?.trim().isNotEmpty ?? false)
          ? updated.displayName!.trim()
          : _name;
    });
  }

  void _onAdminPanel() {
    // Só entra aqui se _isAdmin=true. O backend também precisa validar o perfil de administrador em cada requisição do painel.
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const AdminDashboard()));
  }

  Future<void> _onLogout() async {
    final auth = AuthScope.read(context);
    final ok = await auth.signOut();
    if (!mounted) return;

    if (ok) {
      Navigator.pushNamedAndRemoveUntil(context, '/login', (_) => false);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            auth.errorMessage ?? 'Não foi possível encerrar a sessão.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        automaticallyImplyLeading: false,
        title: Text(
          'Perfil',
          style: GoogleFonts.montserrat(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: AppColors.colorSecondary,
          ),
        ),
      ),
      body: _buildContent(),
    );
  }

  String _formatDate(DateTime? d) {
    if (d == null) return 'Não informado';
    return '${d.day.toString().padLeft(2, '0')}/'
        '${d.month.toString().padLeft(2, '0')}/${d.year}';
  }

  String _display(String? v) =>
      (v == null || v.trim().isEmpty) ? 'Não informado' : v.trim();

  // cartões com os totais do histórico do usuário.
  Widget _buildStats() {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _StatCard(
                label: 'Oferecidas',
                value: _offered,
                icon: Icons.directions_car_outlined,
                color: AppColors.colorPrimary,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _StatCard(
                label: 'Solicitadas',
                value: _requested,
                icon: Icons.assignment_outlined,
                color: AppColors.colorSecondary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _StatCard(
                label: 'Concluídas',
                value: _completed,
                icon: Icons.check_circle_outline,
                color: AppColors.colorGreen,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _StatCard(
                label: 'Canceladas',
                value: _canceled,
                icon: Icons.cancel_outlined,
                color: AppColors.colorRed,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildContent() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _error!,
              style: GoogleFonts.montserrat(color: AppColors.subtitle),
            ),
            TextButton(
              onPressed: _loadProfile,
              child: const Text('Tentar novamente'),
            ),
          ],
        ),
      );
    }

    final p = _profile;
    final phone = (p?.phone?.trim().isNotEmpty ?? false)
        ? '${p!.countryCode} ${p.phone!.trim()}'
        : 'Não informado';

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      child: Column(
        children: [
          
          Align(
            alignment: Alignment.centerRight,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: 'Configurações',
                  onPressed: _openSettings,
                  icon: const Icon(Icons.settings_outlined, size: 22),
                  color: AppColors.colorSecondary,
                  visualDensity: VisualDensity.compact,
                ),
                IconButton(
                  tooltip: 'Notificações',
                  onPressed: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Função disponível em breve'),
                      ),
                    );
                  },
                  icon: const Icon(Icons.notifications_none_outlined, size: 22),
                  color: AppColors.colorSecondary,
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
        
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              ProfileAvatar(
                name: _name,
                size: 72,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _name,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.montserrat(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: AppColors.colorSecondary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'UnDF',
                      style: GoogleFonts.montserrat(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.subtitle,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          _buildStats(),
          const SizedBox(height: 20),
          const _SectionTitle('Dados pessoais'),
          const SizedBox(height: 10),
          _InfoTile(
            icon: Icons.person_outline,
            label: 'Nome',
            value: _display(p?.displayName),
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _InfoTile(
                  icon: Icons.wc_outlined,
                  label: 'Gênero',
                  value: _display(p?.gender),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _InfoTile(
                  icon: Icons.cake_outlined,
                  label: 'Nascimento',
                  value: _formatDate(p?.birthDate),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _InfoTile(
            icon: Icons.phone_outlined,
            label: 'Telefone',
            value: phone,
          ),
          const SizedBox(height: 10),
          _InfoTile(
            icon: Icons.location_on_outlined,
            label: 'Bairro',
            value: _display(p?.neighborhood),
          ),
          const SizedBox(height: 20),
          const _SectionTitle('Dados institucionais'),
          const SizedBox(height: 10),
          _InfoTile(
            icon: Icons.email_outlined,
            label: 'E-mail',
            value: _display(p?.email),
          ),
          const SizedBox(height: 10),
          _InfoTile(
            icon: Icons.badge_outlined,
            label: 'Matrícula',
            value: _display(p?.registration),
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _InfoTile(
                  icon: Icons.schedule_outlined,
                  label: 'Turno',
                  value: _display(p?.shift),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _InfoTile(
                  icon: Icons.school_outlined,
                  label: 'Campus',
                  value: _display(p?.campus),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          if (_isAdmin) ...[
            WideButton(
              label: 'Gerenciamento do UniDrive',
              centered: true,
              color: AppColors.colorPrimary,
              onPressed: _onAdminPanel,
            ),
            const SizedBox(height: 12),
          ],
          WideButton(
            label: 'Sair',
            color: AppColors.colorRed,
            centered: true,
            fontSize: 18,
            fontWeight: FontWeight.w500,
            horizontalMargin: 10,
            onPressed: _onLogout,
          ),
          const SizedBox(height: 90),
        ],
      ),
      
    );
  }
}

/// Cartão de estatística usado no resumo do perfil.
class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String label;
  final int value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      decoration: BoxDecoration(
        color: const Color(0xFFF6F8FA),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: color),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.montserrat(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.subtitle,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '$value',
            style: GoogleFonts.montserrat(
              fontSize: 24,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoTile extends StatelessWidget {
  const _InfoTile({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: const Color(0xFFF6F8FA),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: AppColors.colorPrimary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: GoogleFonts.montserrat(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.subtitle,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: GoogleFonts.montserrat(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: AppColors.text,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Text(
        title,
        style: GoogleFonts.montserrat(
          fontSize: 14,
          fontWeight: FontWeight.w700,
          color: AppColors.subtitle,
        ),
      ),
    );
  }
}
