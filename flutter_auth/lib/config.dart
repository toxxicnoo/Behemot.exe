/// Supabase projekat koji koristi aplikacija.
///
/// Vrednosti ispod su podrazumevane, da bi `flutter run` radio bez dodatnih
/// argumenata. Svaku je moguće zameniti u build-u:
///
/// ```sh
/// flutter run -d chrome --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...
/// ```
///
/// Ovde sme da stoji samo javni (publishable/anon) ključ — on je deo web
/// bundle-a i svako ga može pročitati. Tajni (secret/service_role) ključ ne
/// sme u klijentsku aplikaciju; čuva se na serveru (Edge Functions, backend).
class AppConfig {
  static const supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://dedevdkskzbewxyrxmum.supabase.co',
  );

  /// Novi format javnog ključa (`sb_publishable_...`).
  static const supabasePublishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
    defaultValue: 'sb_publishable_fksoxHaMMgxevidRwZQ4yQ_l9rvYJxD',
  );

  /// Stariji naziv istog javnog ključa (`anon`), ako se prosleđuje.
  static const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

  static String get effectiveAnonKey =>
      supabaseAnonKey.isNotEmpty ? supabaseAnonKey : supabasePublishableKey;

  /// True kada su i URL i javni ključ dostupni.
  static bool get isSupabaseConfigured =>
      supabaseUrl.isNotEmpty && effectiveAnonKey.isNotEmpty;

  /// Opcioni deep link na koji Supabase vraća korisnika posle potvrde mejla.
  static const authRedirectUrl = String.fromEnvironment('AUTH_REDIRECT_URL');

  /// Javni JWKS endpoint projekta (za server-side verifikaciju JWT-a).
  static const supabaseJwksUrl = String.fromEnvironment(
    'SUPABASE_JWKS_URL',
    defaultValue:
        'https://dedevdkskzbewxyrxmum.supabase.co/auth/v1/.well-known/jwks.json',
  );
}
