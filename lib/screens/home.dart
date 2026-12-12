import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../components/home_tab_switcher.dart';
import '../data/repositories/user_repository.dart';
import '../features/auth/auth_scope.dart';
import './tab/caronaTab.dart';
import './tab/solicitarTab.dart';

class Home extends StatefulWidget {
  const Home({super.key});

  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 2, vsync: this);
  final _profiles = const ProfileRepository();
  String _userName = 'Usuário';
  String? _activeUserId;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final user = AuthScope.of(context).user;
    if (user?.id == _activeUserId) return;

    _activeUserId = user?.id;
    if (user == null) {
      _userName = 'Usuário';
      return;
    }

    final metadataName = user.userMetadata?['display_name']?.toString().trim();
    final emailName = user.email?.split('@').first.trim();
    final fallbackName = metadataName != null && metadataName.isNotEmpty
        ? metadataName
        : (emailName?.isNotEmpty ?? false)
        ? emailName!
        : 'Usuário';
    _userName = fallbackName;
    _loadUserName(user.id, fallbackName);
  }

  Future<void> _loadUserName(String userId, String fallbackName) async {
    try {
      final profile = await _profiles.getById(userId);
      if (!mounted || _activeUserId != userId) return;

      final displayName = profile?.displayName?.trim();
      setState(() {
        _userName = displayName != null && displayName.isNotEmpty
            ? displayName
            : fallbackName;
      });
    } catch (_) {
      if (!mounted || _activeUserId != userId) return;
      setState(() => _userName = fallbackName);
      _showMessage('Não foi possível carregar o nome do perfil.');
    }
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  void _showMessage(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: AnimatedBuilder(
        animation: _tabs.animation!,
        builder: (context, _) {
          final caronaSelected = _tabs.index == 1;
          return SafeArea(
            bottom: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (!caronaSelected) ...[
                        Text(
                          'Olá, $_userName!',
                          style: const TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w800,
                            color: AppColors.colorSecondary,
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],
                      HomeTabSwitcher(controller: _tabs),
                      if (!caronaSelected) const SizedBox(height: 16),
                    ],
                  ),
                ),
              
                Expanded(
                  child: caronaSelected
                      ? const CaronaSheet()
                      : const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 16),
                          child: SolicitarTab(),
                        ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
