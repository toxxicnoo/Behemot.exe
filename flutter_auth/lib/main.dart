import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app_theme.dart';
import 'config.dart';
import 'models/course.dart';
import 'run_track_app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Rute iz assets/gpx/*.gpx — ako fajl nedostaje, ostaje ugrađena aproksimacija.
  await CourseStore.load();

  // Supabase se pokreće samo kada su kredencijali prosleđeni preko
  // --dart-define. Bez njih aplikacija radi lokalno, bez auth backend-a.
  if (AppConfig.isSupabaseConfigured) {
    await Supabase.initialize(
      url: AppConfig.supabaseUrl,
      publishableKey: AppConfig.effectiveAnonKey,
    );
  }

  runApp(const AuthApp());
}

class AuthApp extends StatelessWidget {
  const AuthApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Beogradski Maraton — RunTrack',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme(),
      darkTheme: AppTheme.darkTheme(),
      themeMode: ThemeMode.dark,
      home: RunTrackApp(
        onSosPressed: () {
          // SOS callback - in production this would send to a backend service
          debugPrint('SOS signal sent!');
        },
      ),
    );
  }
}
