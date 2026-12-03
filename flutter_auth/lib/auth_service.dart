import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';

class AuthService {
  AuthService([SupabaseClient? client])
      : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  Stream<AuthState> get authStateChanges => _client.auth.onAuthStateChange;

  Session? get currentSession => _client.auth.currentSession;

  User? get currentUser => _client.auth.currentUser;

  Future<void> signIn({required String email, required String password}) {
    return _client.auth.signInWithPassword(email: email, password: password);
  }

  /// Returns true when the user is signed in immediately. Returns false when
  /// Supabase sent a confirmation email and the user must confirm first.
  Future<bool> signUp({
    required String email,
    required String password,
    String? displayName,
  }) async {
    final response = await _client.auth.signUp(
      email: email,
      password: password,
      emailRedirectTo: AppConfig.authRedirectUrl.isEmpty
          ? null
          : AppConfig.authRedirectUrl,
      data: (displayName == null || displayName.isEmpty)
          ? null
          : {'display_name': displayName},
    );
    return response.session != null;
  }

  Future<void> signOut() => _client.auth.signOut();
}

/// Maps Supabase errors to messages that do not reveal whether an account exists.
String describeAuthError(AuthException error) {
  return switch (error.code) {
    'invalid_credentials' => 'Invalid email or password.',
    'email_not_confirmed' => 'Please confirm your email before signing in.',
    'weak_password' => 'Choose a stronger password with at least 8 characters.',
    'user_already_exists' ||
    'email_exists' =>
      'We could not create an account with that email. Try signing in instead.',
    'over_request_rate_limit' ||
    'over_email_send_rate_limit' =>
      'Too many attempts. Please wait a moment and try again.',
    _ => 'Something went wrong. Please try again.',
  };
}
