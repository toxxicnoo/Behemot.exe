import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';

/// Uloge u aplikaciji, čuvaju se u `user_metadata` naloga.
const String kRoleRunner = 'runner';
const String kRoleFan = 'fan';

/// Ključevi profila u `user_metadata` — bez dodatne tabele u bazi.
abstract final class ProfileKeys {
  static const displayName = 'display_name';
  static const role = 'role';
  static const bib = 'bib';
  static const followedBibs = 'followed_bibs';
}

/// Podaci o prijavljenom korisniku koje ekrani koriste.
@immutable
class AppProfile {
  const AppProfile({
    required this.id,
    required this.email,
    required this.displayName,
    required this.role,
    this.bib,
    this.followedBibs = const <String>[],
  });

  final String id;
  final String email;
  final String displayName;

  /// [kRoleRunner] ili [kRoleFan].
  final String role;

  /// Startni broj trkača, ako postoji.
  final String? bib;

  /// BIB-ovi koje navijač prati.
  final List<String> followedBibs;

  bool get isRunner => role == kRoleRunner;
  bool get isFan => !isRunner;

  /// Profil za demo režim (bez naloga i bez mreže).
  factory AppProfile.demo({
    required String role,
    String? bib,
    String displayName = 'Demo',
    List<String> followedBibs = const <String>[],
  }) {
    return AppProfile(
      id: 'demo-$role',
      email: '',
      displayName: displayName,
      role: role,
      bib: bib,
      followedBibs: followedBibs,
    );
  }

  AppProfile copyWith({List<String>? followedBibs}) {
    return AppProfile(
      id: id,
      email: email,
      displayName: displayName,
      role: role,
      bib: bib,
      followedBibs: followedBibs ?? this.followedBibs,
    );
  }

  /// Čita profil iz Supabase korisnika; `null` ako korisnika nema.
  static AppProfile? fromUser(User? user) {
    if (user == null) return null;

    final meta = user.userMetadata ?? const <String, dynamic>{};
    final email = user.email ?? '';
    final bib = (meta[ProfileKeys.bib] as Object?)?.toString().trim();
    final rawRole = (meta[ProfileKeys.role] as Object?)?.toString();
    final name = (meta[ProfileKeys.displayName] as Object?)?.toString().trim();

    final role = rawRole == kRoleRunner || rawRole == kRoleFan
        ? rawRole!
        : (bib != null && bib.isNotEmpty ? kRoleRunner : kRoleFan);

    final followed = <String>[];
    final rawFollowed = meta[ProfileKeys.followedBibs];
    if (rawFollowed is List) {
      for (final item in rawFollowed) {
        final value = item?.toString().trim() ?? '';
        if (value.isNotEmpty && !followed.contains(value)) followed.add(value);
      }
    }

    return AppProfile(
      id: user.id,
      email: email,
      displayName: (name == null || name.isEmpty) ? nameFromEmail(email) : name,
      role: role,
      bib: (bib == null || bib.isEmpty) ? null : bib,
      followedBibs: followed,
    );
  }
}

/// `luka@primer.rs` -> `Luka`, kada nalog nema sačuvano ime.
String nameFromEmail(String email) {
  final local = email.split('@').first.replaceAll(RegExp(r'[._\-]+'), ' ').trim();
  if (local.isEmpty) return 'Korisnik';
  return local[0].toUpperCase() + local.substring(1);
}

/// Ishod registracije.
enum SignUpState {
  /// Nalog je aktivan i korisnik je odmah prijavljen.
  active,

  /// Supabase je poslao mejl — korisnik mora da potvrdi nalog pre prijave.
  pendingConfirmation,
}

class SignUpResult {
  const SignUpResult(this.state, this.profile);

  final SignUpState state;
  final AppProfile? profile;
}

/// Zajednički interfejs za Supabase i demo režim (lakše testiranje).
abstract class AuthGateway {
  /// Da li je backend uključen.
  bool get isSupabase;

  /// Klijent ka bazi (za tabele/realtime); `null` u demo režimu i testovima.
  SupabaseClient? get client;

  /// Profil iz sačuvane sesije, ako postoji.
  AppProfile? get currentProfile;

  Future<AppProfile> signIn({required String email, required String password});

  Future<SignUpResult> signUp({
    required String role,
    required String displayName,
    required String email,
    required String password,
    String? bib,
    List<String> followedBibs,
  });

  Future<void> signOut();

  /// Dodaje BIB u listu praćenih trkača prijavljenog navijača.
  Future<void> follow(String bib);

  /// Otkazuje pretplatu na promene sesije.
  void dispose() {}
}

/// Supabase Auth implementacija.
class SupabaseAuthGateway implements AuthGateway {
  SupabaseAuthGateway({SupabaseClient? client, bool? enabled})
      : _client = client,
        _enabled = enabled;

  final SupabaseClient? _client;
  final bool? _enabled;

  SupabaseClient get _sb => _client ?? Supabase.instance.client;

  @override
  bool get isSupabase => _enabled ?? AppConfig.isSupabaseConfigured;

  @override
  SupabaseClient? get client => isSupabase ? _sb : null;

  @override
  AppProfile? get currentProfile =>
      isSupabase ? AppProfile.fromUser(_sb.auth.currentUser) : null;

  @override
  Future<AppProfile> signIn({
    required String email,
    required String password,
  }) async {
    final response = await _sb.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
    final profile = AppProfile.fromUser(response.user);
    if (profile == null) {
      throw const AuthException('Nalog nema sačuvan profil.');
    }
    return profile;
  }

  @override
  Future<SignUpResult> signUp({
    required String role,
    required String displayName,
    required String email,
    required String password,
    String? bib,
    List<String> followedBibs = const <String>[],
  }) async {
    final cleanBib = bib?.trim() ?? '';
    final response = await _sb.auth.signUp(
      email: email.trim(),
      password: password,
      emailRedirectTo:
          AppConfig.authRedirectUrl.isEmpty ? null : AppConfig.authRedirectUrl,
      data: <String, dynamic>{
        ProfileKeys.displayName: displayName.trim(),
        ProfileKeys.role: role,
        if (cleanBib.isNotEmpty) ProfileKeys.bib: cleanBib,
        if (followedBibs.isNotEmpty) ProfileKeys.followedBibs: followedBibs,
      },
    );

    final profile = AppProfile.fromUser(response.user);
    if (response.session == null) {
      return SignUpResult(SignUpState.pendingConfirmation, profile);
    }
    return SignUpResult(SignUpState.active, profile);
  }

  @override
  Future<void> signOut() => _sb.auth.signOut();

  @override
  Future<void> follow(String bib) async {
    final user = _sb.auth.currentUser;
    final cleanBib = bib.trim();
    if (user == null || cleanBib.isEmpty) return;

    final followed = <String>[
      ...?AppProfile.fromUser(user)?.followedBibs,
    ];
    if (followed.contains(cleanBib)) return;
    followed.add(cleanBib);

    await _sb.auth.updateUser(
      UserAttributes(
        data: <String, dynamic>{ProfileKeys.followedBibs: followed},
      ),
    );
  }

  @override
  void dispose() {}
}

/// Poruke o greškama na srpskom, bez otkrivanja da li nalog postoji.
String authErrorSr(Object error) {
  if (error is AuthException) {
    return switch (error.code) {
      'invalid_credentials' => 'Pogrešan email ili lozinka.',
      'email_not_confirmed' => 'Potvrdi mejl pre prijave.',
      'weak_password' => 'Lozinka mora imati najmanje 8 karaktera.',
      'user_already_exists' ||
      'email_exists' =>
        'Nalog sa tim mejlom već postoji. Prijavi se.',
      'signup_disabled' => 'Registracija je isključena za ovaj projekat.',
      'over_request_rate_limit' ||
      'over_email_send_rate_limit' =>
        'Previše pokušaja. Sačekaj pa probaj ponovo.',
      'validation_failed' => 'Proveri email i lozinku.',
      _ => error.message,
    };
  }

  final text = error.toString().toLowerCase();
  if (text.contains('socketexception') ||
      text.contains('failed host lookup') ||
      text.contains('clientexception') ||
      text.contains('xmlhttprequest') ||
      text.contains('network')) {
    return 'Nema veze sa serverom. Proveri internet vezu.';
  }
  return 'Nešto je pošlo po zlu. Pokušaj ponovo.';
}

// ---------------------------------------------------------------------------
// Stariji API — koriste ga welcome/login/sign_up ekrani.
// ---------------------------------------------------------------------------

class AuthService {
  AuthService([SupabaseClient? client]) : _client = client;

  final SupabaseClient? _client;

  SupabaseClient get _sb => _client ?? Supabase.instance.client;

  Stream<AuthState> get authStateChanges => _sb.auth.onAuthStateChange;

  Session? get currentSession => _sb.auth.currentSession;

  User? get currentUser => _sb.auth.currentUser;

  Future<void> signIn({required String email, required String password}) {
    return _sb.auth.signInWithPassword(email: email, password: password);
  }

  /// Returns true when the user is signed in immediately. Returns false when
  /// Supabase sent a confirmation email and the user must confirm first.
  Future<bool> signUp({
    required String email,
    required String password,
    String? displayName,
  }) async {
    final response = await _sb.auth.signUp(
      email: email,
      password: password,
      emailRedirectTo: AppConfig.authRedirectUrl.isEmpty
          ? null
          : AppConfig.authRedirectUrl,
      data: (displayName == null || displayName.isEmpty)
          ? null
          : <String, dynamic>{ProfileKeys.displayName: displayName},
    );
    return response.session != null;
  }

  Future<void> signOut() => _sb.auth.signOut();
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
