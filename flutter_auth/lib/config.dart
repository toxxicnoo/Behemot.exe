class AppConfig {
  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

  /// Optional deep link that Supabase redirects to after email confirmation.
  static const authRedirectUrl = String.fromEnvironment('AUTH_REDIRECT_URL');
}
