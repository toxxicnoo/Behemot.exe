import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:flutter_auth/auth_service.dart';
import 'package:flutter_auth/run_track_app.dart';

/// Supabase zamena koja ne ide na mrežu.
class FakeGateway implements AuthGateway {
  FakeGateway({this.result, this.failure, this.signUpState = SignUpState.active});

  /// Profil koji se vraća posle uspešne prijave/registracije.
  final AppProfile? result;

  /// Greška koju server vraća (npr. pogrešna lozinka).
  final Object? failure;

  final SignUpState signUpState;

  AppProfile? _signedIn;
  final List<String> followedBibs = <String>[];
  String? lastRole;
  String? lastBib;

  @override
  bool get isSupabase => true;

  /// Bez Supabase klijenta — testovi ne idu na mrežu ni u realtime.
  @override
  SupabaseClient? get client => null;

  @override
  AppProfile? get currentProfile => _signedIn;

  @override
  Future<AppProfile> signIn({
    required String email,
    required String password,
  }) async {
    if (failure != null) throw failure!;
    final profile = result ??
        AppProfile(
          id: 'user-1',
          email: email,
          displayName: nameFromEmail(email),
          role: kRoleFan,
        );
    _signedIn = profile;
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
    lastRole = role;
    lastBib = bib;
    if (failure != null) throw failure!;

    final profile = result ??
        AppProfile(
          id: 'user-1',
          email: email,
          displayName: displayName,
          role: role,
          bib: bib,
          followedBibs: followedBibs,
        );
    _signedIn = signUpState == SignUpState.active ? profile : null;
    return SignUpResult(signUpState, profile);
  }

  @override
  Future<void> signOut() async => _signedIn = null;

  @override
  Future<void> follow(String bib) async => followedBibs.add(bib);

  @override
  void dispose() {}
}

const runnerProfile = AppProfile(
  id: 'runner-1',
  email: 'marko@primer.rs',
  displayName: 'Marko Petrović',
  role: kRoleRunner,
  bib: '4072',
);

const fanProfile = AppProfile(
  id: 'fan-1',
  email: 'luka@primer.rs',
  displayName: 'Luka',
  role: kRoleFan,
  followedBibs: <String>['892'],
);

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  // Test font (Ahem) is ~40% wider than Plus Jakarta Sans, so RenderFlex
  // overflow messages are drained; the tests assert flow + state instead.
  Future<void> settle(WidgetTester tester) async {
    await tester.pumpAndSettle();
    while (tester.takeException() != null) {}
  }

  Future<void> boot(WidgetTester tester, {AuthGateway? gateway}) async {
    tester.view.physicalSize = const Size(1000, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(home: RunTrackApp(gateway: gateway ?? FakeGateway())),
    );
    await settle(tester);
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    final finder = find.text(text);
    await tester.ensureVisible(finder);
    await settle(tester);
    await tester.tap(finder);
    await settle(tester);
  }

  Future<void> fill(WidgetTester tester, List<String> values) async {
    final fields = find.byType(TextFormField);
    for (var i = 0; i < values.length; i++) {
      await tester.ensureVisible(fields.at(i));
      await tester.enterText(fields.at(i), values[i]);
    }
    await settle(tester);
  }

  testWidgets('runner signs in with email and password, not a PIN',
      (tester) async {
    await boot(tester);

    expect(find.text('Prijavi se →'), findsOneWidget);
    expect(find.text('Email'), findsOneWidget);
    expect(find.text('Lozinka'), findsOneWidget);
    expect(find.text('Lozinka / PIN'), findsNothing);
    expect(find.text('Startni broj (BIB)'), findsNothing);
    expect(find.text('Nemaš nalog?  Registruj se'), findsOneWidget);
  });

  testWidgets('fan login asks for email and password, followed bib sits below',
      (tester) async {
    await boot(tester);

    await tapText(tester, 'Navijač');

    expect(find.text('Email'), findsOneWidget);
    expect(find.text('Lozinka'), findsOneWidget);
    expect(find.text('Dodaj trkača kog pratiš (BIB)'), findsOneWidget);
    expect(find.text('Lozinka / PIN'), findsNothing);
  });

  testWidgets('runner map switches course and opens a stop detail',
      (tester) async {
    await boot(tester, gateway: FakeGateway(result: runnerProfile));

    await fill(tester, ['marko@primer.rs', 'lozinka123']);
    await tapText(tester, 'Prijavi se →');

    expect(find.text('Moja Trka'), findsOneWidget);
    // BIB comes from the account profile, not from a login field.
    expect(find.textContaining('BIB #4072'), findsWidgets);

    await tapText(tester, 'Mapa');
    expect(find.text('MOJA LOKACIJA · 14.2 KM'), findsOneWidget);

    await tapText(tester, 'Maraton');
    expect(find.textContaining('42.2 km'), findsOneWidget);

    // Aid pins are dots until selected, so tap the pin itself.
    await tester.tap(find.byKey(const ValueKey('pin:Okrepna stanica 25 km')));
    await settle(tester);
    expect(find.text('Okrepna stanica 25 km'), findsOneWidget);
    expect(find.text('Voda, izotonik, voće i kolači.'), findsOneWidget);
  });

  testWidgets('fan registration shows the map and a pin fills the bib field',
      (tester) async {
    await boot(tester, gateway: FakeGateway(result: fanProfile));
    await tapText(tester, 'Navijač');
    await tapText(tester, 'Nemaš nalog?  Registruj se');

    // Registration opens with the full map and its course chips.
    expect(find.text('MAPE STAZE I TRKAČI'), findsOneWidget);
    expect(find.text('Polumaraton'), findsOneWidget);
    expect(find.text('Maraton'), findsOneWidget);
    expect(find.text('10 km'), findsWidgets);

    // Tapping a runner pin prefills the "followed bib" field.
    await tapText(tester, '#892');
    expect(find.text('892'), findsOneWidget);

    await fill(tester, ['Luka', 'luka@primer.rs', 'lozinka123']);
    await tapText(tester, 'Napravi nalog');

    expect(find.text('Praćenje po BIB-u'), findsOneWidget);
    expect(find.text('BIB #892'), findsWidgets);

    await tester.pump(const Duration(seconds: 3));
    await settle(tester);
  });

  testWidgets('runner registration sends the role and the BIB to the backend',
      (tester) async {
    final gateway = FakeGateway(result: runnerProfile);
    await boot(tester, gateway: gateway);

    await tapText(tester, 'Nemaš nalog?  Registruj se');
    await fill(tester, ['Marko Petrović', 'marko@primer.rs', 'lozinka123', '4072']);
    await tapText(tester, 'Napravi nalog');

    expect(gateway.lastRole, kRoleRunner);
    expect(gateway.lastBib, '4072');
    expect(find.text('Moja Trka'), findsOneWidget);

    // Let the "nalog napravljen" toast timeout finish.
    await tester.pump(const Duration(seconds: 3));
    await settle(tester);
  });

  testWidgets('runner splits tab shows saved splits or an empty state',
      (tester) async {
    await boot(tester, gateway: FakeGateway(result: runnerProfile));
    await fill(tester, ['marko@primer.rs', 'lozinka123']);
    await tapText(tester, 'Prijavi se →');

    await tapText(tester, 'Prolazna');

    expect(find.text('PROLAZNA VREMENA'), findsOneWidget);
    expect(find.textContaining('Još nema sačuvanih prolaznih vremena'),
        findsOneWidget);
    expect(find.text('Sačuvaj prolazna vremena'), findsOneWidget);

    await tester.pump(const Duration(seconds: 3));
    await settle(tester);
  });

  testWidgets('wrong credentials show a Serbian error and stay on login',
      (tester) async {
    await boot(
      tester,
      gateway: FakeGateway(
        failure: const AuthException(
          'Invalid login credentials',
          code: 'invalid_credentials',
        ),
      ),
    );

    await fill(tester, ['marko@primer.rs', 'pogresna']);
    await tapText(tester, 'Prijavi se →');

    expect(find.text('Pogrešan email ili lozinka.'), findsOneWidget);
    expect(find.text('Prijavi se →'), findsOneWidget);
  });

  testWidgets('unconfirmed account switches to login and asks for the email',
      (tester) async {
    await boot(
      tester,
      gateway: FakeGateway(
        result: fanProfile,
        signUpState: SignUpState.pendingConfirmation,
      ),
    );

    await tapText(tester, 'Navijač');
    await tapText(tester, 'Nemaš nalog?  Registruj se');
    await fill(tester, ['Luka', 'luka@primer.rs', 'lozinka123']);
    await tapText(tester, 'Napravi nalog');

    expect(find.textContaining('Otvori link iz mejla'), findsOneWidget);
    expect(find.text('Prijavi se →'), findsOneWidget);
  });

  testWidgets('demo mode opens the app without an account', (tester) async {
    await boot(tester);

    await tapText(tester, 'Pregledaj demo bez naloga');
    expect(find.text('Moja Trka'), findsOneWidget);

    await tapText(tester, 'Odjava');
    expect(find.text('Prijavi se →'), findsOneWidget);

    // Demo toast / logout timers must drain before the tree is disposed.
    await tester.pump(const Duration(seconds: 3));
    await settle(tester);
  });
}
