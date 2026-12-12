import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../data/repositories/auth_repository.dart';

// Estado de autenticação da aplicação.
class AuthController extends ChangeNotifier {
  AuthController(this._repository) {
    _subscription = _repository.authChanges.listen((state) {
      _user = state.session?.user;
      notifyListeners();
    });
    _user = _repository.currentUser;
  }

  final AuthRepository _repository;
  StreamSubscription<AuthState>? _subscription;

  User? _user;
  bool _isLoading = false;
  String? _errorMessage;

  User? get user => _user;
  bool get isAuthenticated => _user != null;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  Future<bool> signIn({
    required String email,
    required String password,
  }) async {
    _setLoading(true);
    _errorMessage = null;

    try {
      final response = await _repository.signIn(
        email: email,
        password: password,
      );
      if (response.session == null) {
        _errorMessage = 'Não foi possível iniciar a sessão. Tente novamente.';
        return false;
      }
      return true;
    } on AuthException catch (error) {
      _errorMessage = error.message;
      return false;
    } catch (_) {
      _errorMessage = 'Não foi possível conectar. Verifique sua internet.';
      return false;
    } finally {
      _setLoading(false);
    }
  }

  Future<bool> signUp({
    required String email,
    required String password,
    Map<String, dynamic>? metadata,
  }) async {
    _setLoading(true);
    _errorMessage = null;

    try {
      await _repository.signUp(
        email: email,
        password: password,
        metadata: metadata,
      );
      return true;
    } on AuthException catch (error) {
      _errorMessage = error.message;
      return false;
    } catch (_) {
      _errorMessage = 'Não foi possível conectar. Verifique sua internet.';
      return false;
    } finally {
      _setLoading(false);
    }
  }

  Future<bool> signOut() async {
    _setLoading(true);
    _errorMessage = null;

    try {
      await _repository.signOut();
      return true;
    } on AuthException catch (error) {
      _errorMessage = error.message;
      return false;
    } catch (_) {
      _errorMessage = 'Não foi possível encerrar a sessão.';
      return false;
    } finally {
      _setLoading(false);
    }
  }

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  void _setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}
