import 'package:supabase_flutter/supabase_flutter.dart';

//autenticação
abstract class AuthRepository {
  User? get currentUser;
  Session? get currentSession;
  Stream<AuthState> get authChanges;

  Future<AuthResponse> signIn({
    required String email,
    required String password,
  });

  Future<AuthResponse> signUp({
    required String email,
    required String password,
    Map<String, dynamic>? metadata,
  });

  Future<void> signOut();
}
