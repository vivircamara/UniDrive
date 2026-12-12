import 'package:supabase_flutter/supabase_flutter.dart';

import '../sources/supabase/auth_data_source.dart';
import 'auth_repository.dart';

// interface usando Supabase Auth.
class SupabaseAuthRepository implements AuthRepository {
  SupabaseAuthRepository(this._source);

  final AuthDataSource _source;

  @override
  User? get currentUser => _source.currentUser;

  @override
  Session? get currentSession => _source.currentSession;

  @override
  Stream<AuthState> get authChanges => _source.authChanges;

  @override
  Future<AuthResponse> signIn({
    required String email,
    required String password,
  }) =>
      _source.signInWithEmail(email: email, password: password);

  @override
  Future<AuthResponse> signUp({
    required String email,
    required String password,
    Map<String, dynamic>? metadata,
  }) =>
      _source.signUpWithEmail(
        email: email,
        password: password,
        metadata: metadata,
      );

  @override
  Future<void> signOut() => _source.signOut();
}
