import 'package:flutter/material.dart';

import 'auth_controller.dart';

// Garante que rotas públicas/privadas respeitem a sessão do Supabase.
// - Sessão ativa em `/`, `/login` ou `/cadastro` -> vai para `/home`.
// - Sem sessão em uma rota protegida -> vai para `/login`.
// Também trata a restauração automática de sessão feita pelo Supabase na inicialização do app.
class AuthRouteObserver extends NavigatorObserver {
  AuthRouteObserver(this._controller) {
    _controller.addListener(_onAuthChanged);
  }

  final AuthController _controller;

  static const _publicRoutes = {'/', '/login', '/cadastro'};
  static const _protectedRoutes = {
    '/home',
    '/descubra',
    '/historico',
    '/conta',
  };

  String? _currentName;
  bool _scheduled = false;
  bool _redirecting = false;

  @override
  void didPush(Route route, Route? previousRoute) {
    _currentName = route.settings.name;
    _scheduleRedirect();
  }

  @override
  void didPop(Route route, Route? previousRoute) {
    if (_currentName == route.settings.name) {
      _currentName = previousRoute?.settings.name;
    }
    _scheduleRedirect();
  }

  @override
  void didReplace({Route? newRoute, Route? oldRoute}) {
    _currentName = newRoute?.settings.name;
    _scheduleRedirect();
  }

  @override
  void didRemove(Route route, Route? previousRoute) {
    if (_currentName == route.settings.name) {
      _currentName = previousRoute?.settings.name;
    }
    _scheduleRedirect();
  }

  void _onAuthChanged() => _scheduleRedirect();

  void _scheduleRedirect() {
    if (_scheduled || _redirecting) return;
    _scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      _redirect();
    });
  }

  void _redirect() {
    final navigator = this.navigator;
    final routeName = _currentName;
    if (navigator == null || !navigator.mounted || routeName == null) return;

    final authenticated = _controller.isAuthenticated;
    if (authenticated && _publicRoutes.contains(routeName)) {
      _go(navigator, '/home');
    } else if (!authenticated && _protectedRoutes.contains(routeName)) {
      _go(navigator, '/login');
    }
  }

  void _go(NavigatorState navigator, String routeName) {
    _redirecting = true;
    navigator
        .pushNamedAndRemoveUntil(routeName, (_) => false)
        .whenComplete(() => _redirecting = false);
  }

  void dispose() {
    _controller.removeListener(_onAuthChanged);
  }
}
