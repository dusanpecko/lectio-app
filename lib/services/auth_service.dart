import 'package:supabase_flutter/supabase_flutter.dart';

import '../utils/app_logger.dart';

class AuthService {
  static AuthService? _instance;
  static AuthService get instance => _instance ??= AuthService._internal();

  static void setInstanceForTesting(AuthService service) {
    _instance = service;
  }

  final SupabaseClient _client;

  AuthService._internal({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  // Sign In with Email and Password
  Future<AuthResponse> signIn({
    required String email,
    required String password,
  }) async {
    return await _client.auth.signInWithPassword(
      email: email,
      password: password,
    );
  }

  // Reset Password
  Future<void> resetPassword({
    required String email,
    required String redirectTo,
  }) async {
    await _client.auth.resetPasswordForEmail(email, redirectTo: redirectTo);
  }

  // Sign In with Google
  Future<bool> signInWithGoogle({required String redirectTo}) async {
    try {
      return await _client.auth.signInWithOAuth(
        OAuthProvider.google,
        redirectTo: redirectTo,
        authScreenLaunchMode: LaunchMode.externalApplication,
      );
    } catch (e) {
      appLogger.e('Error signing in with Google: $e');
      rethrow;
    }
  }

  // Sign In with Apple (natívny flow - volá sa z auth_screen.dart priamo)
  Future<AuthResponse> signInWithAppleNative({
    required String idToken,
    required String nonce,
  }) async {
    try {
      return await _client.auth.signInWithIdToken(
        provider: OAuthProvider.apple,
        idToken: idToken,
        nonce: nonce,
      );
    } catch (e) {
      appLogger.e('Error signing in with Apple: $e');
      rethrow;
    }
  }

  // Sign Out
  Future<void> signOut() async {
    await _client.auth.signOut();
  }

  // Get Current Session
  Session? get currentSession => _client.auth.currentSession;

  // Stream Auth State
  Stream<AuthState> get onAuthStateChange => _client.auth.onAuthStateChange;
}
