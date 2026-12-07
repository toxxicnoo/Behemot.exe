import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/course.dart';

/// Jedna pozicija trkača sa servera (tabela `positions`).
class LivePosition {
  const LivePosition({
    required this.bib,
    required this.courseId,
    required this.progress,
    required this.distanceKm,
    required this.pace,
    this.updatedAt,
  });

  final String bib;
  final String courseId;

  /// 0..1 — gde je trkač na svojoj stazi.
  final double progress;
  final double distanceKm;
  final String pace;
  final DateTime? updatedAt;

  RaceCourse get course => courseById(courseId);

  factory LivePosition.fromRow(Map<String, dynamic> row) {
    final progress = (row['progress'] as num?)?.toDouble() ?? 0;
    return LivePosition(
      bib: (row['bib'] as Object?)?.toString() ?? '',
      courseId: (row['course'] as Object?)?.toString() ?? kHalfMarathon.id,
      progress: progress.clamp(0.0, 1.0),
      distanceKm: (row['distance_km'] as num?)?.toDouble() ?? 0,
      pace: (row['pace'] as Object?)?.toString() ?? '—',
      updatedAt:
          DateTime.tryParse((row['updated_at'] as Object?)?.toString() ?? ''),
    );
  }

  /// Poruka se starija od 2 minuta smatra izgubljenom.
  /// Ako nema updated_at (ili je null), tretiraj zapis kao zastareo.
  bool get isStale {
    final at = updatedAt;
    if (at == null) return true;
    return DateTime.now().toUtc().difference(at.toUtc()).inSeconds > 120;
  }
}

/// Prolazno vreme trkača (tabela `splits`).
class SplitRow {
  const SplitRow({required this.distanceKm, required this.elapsedSeconds});

  final double distanceKm;
  final int elapsedSeconds;

  /// Tempo za taj split, npr. `4:48 /km`.
  String get paceLabel {
    if (distanceKm <= 0) return '—';
    final secondsPerKm = elapsedSeconds / distanceKm;
    final minutes = secondsPerKm ~/ 60;
    final seconds = (secondsPerKm % 60).round();
    return '$minutes:${seconds.toString().padLeft(2, '0')} /km';
  }

  String get elapsedLabel {
    final hours = elapsedSeconds ~/ 3600;
    final minutes = (elapsedSeconds % 3600) ~/ 60;
    final seconds = elapsedSeconds % 60;
    final mm = minutes.toString().padLeft(2, '0');
    final ss = seconds.toString().padLeft(2, '0');
    return hours > 0 ? '$hours:$mm:$ss' : '$mm:$ss';
  }

  factory SplitRow.fromRow(Map<String, dynamic> row) => SplitRow(
        distanceKm: (row['distance_km'] as num?)?.toDouble() ?? 0,
        elapsedSeconds: (row['elapsed_seconds'] as num?)?.toInt() ?? 0,
      );
}

/// Pristup bazi. Kada klijent nije prosleđen (demo režim, testovi),
/// sve metode su bezbedni "no-op" i aplikacija radi bez mreže.
class RaceRepository {
  RaceRepository({SupabaseClient? client}) : _client = client;

  final SupabaseClient? _client;

  bool get isEnabled => _client != null;

  SupabaseClient get _sb => _client!;

  String? get _uid => isEnabled ? _sb.auth.currentUser?.id : null;

  /// Upisuje profil u `profiles` (trigger to već radi za nove naloge,
  /// ovo pokriva stare naloge i promene imena/BIB-a).
  Future<void> ensureProfile({
    required String id,
    required String displayName,
    required String role,
    String? bib,
  }) async {
    if (!isEnabled) return;
    final cleanBib = bib?.trim();
    await _sb.from('profiles').upsert(<String, dynamic>{
      'id': id,
      'display_name': displayName,
      'role': role,
      if (cleanBib != null && cleanBib.isNotEmpty) 'bib': cleanBib,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    });
  }

  // --- praćenja ------------------------------------------------------------

  Future<List<String>> fetchMyFollows() async {
    if (!isEnabled || _uid == null) return const <String>[];
    final rows = await _sb
        .from('follows')
        .select('bib, created_at')
        .eq('fan_id', _uid!)
        .order('created_at');
    return <String>[
      for (final row in rows) (row['bib'] as Object?).toString(),
    ];
  }

  Future<void> addFollow(String bib) async {
    if (!isEnabled || _uid == null || bib.trim().isEmpty) return;
    await _sb.from('follows').upsert(
      <String, dynamic>{'fan_id': _uid, 'bib': bib.trim()},
      onConflict: 'fan_id,bib',
    );
  }

  Future<void> removeFollow(String bib) async {
    if (!isEnabled || _uid == null) return;
    await _sb.from('follows').delete().eq('fan_id', _uid!).eq('bib', bib);
  }

  // --- povratne informacije -----------------------------------------------

  Future<void> saveFeedback({
    required String category,
    required String message,
  }) async {
    final cleanMessage = message.trim();
    if (!isEnabled || _uid == null || cleanMessage.isEmpty) return;
    await _sb.from('feedback').insert(<String, dynamic>{
      'user_id': _uid,
      'category': category,
      'message': cleanMessage,
    });
  }

  // --- pozicije ------------------------------------------------------------

  /// Trkač upisuje svoju trenutnu poziciju.
  Future<void> pushPosition({
    required String bib,
    required String courseId,
    required double progress,
    required double distanceKm,
    required String pace,
    double? lat,
    double? lng,
  }) async {
    final cleanBib = bib.trim();
    if (!isEnabled || _uid == null || cleanBib.isEmpty) return;
    await _sb.from('positions').upsert(
      <String, dynamic>{
        'bib': cleanBib,
        'runner_id': _uid,
        'course': courseId,
        'progress': progress.clamp(0.0, 1.0),
        'distance_km': double.parse(distanceKm.toStringAsFixed(2)),
        'pace': pace,
        if (lat != null) 'lat': lat,
        if (lng != null) 'lng': lng,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      },
      onConflict: 'bib',
    );
  }

  Future<List<LivePosition>> fetchPositions(List<String> bibs) async {
    if (!isEnabled || bibs.isEmpty) return const <LivePosition>[];
    final cleanBibs =
        bibs.map((b) => b.trim()).where((b) => b.isNotEmpty).toSet().toList();
    if (cleanBibs.isEmpty) return const <LivePosition>[];
    final rows =
        await _sb.from('positions').select().inFilter('bib', cleanBibs);
    return rows.map(LivePosition.fromRow).toList();
  }

  /// Sve pozicije, uživo (Supabase Realtime).
  Stream<List<LivePosition>> watchPositions() {
    if (!isEnabled) return Stream<List<LivePosition>>.value(const []);
    return _sb.from('positions').stream(primaryKey: <String>['bib']).map(
        (rows) => rows.map(LivePosition.fromRow).toList());
  }

  // --- prolazna vremena ----------------------------------------------------

  Future<void> saveSplits({
    required String bib,
    required List<SplitRow> splits,
  }) async {
    final cleanBib = bib.trim();
    if (!isEnabled || _uid == null || cleanBib.isEmpty || splits.isEmpty)
      return;
    await _sb.from('splits').upsert(
      [
        for (final split in splits)
          <String, dynamic>{
            'bib': cleanBib,
            'runner_id': _uid,
            'distance_km': double.parse(split.distanceKm.toStringAsFixed(2)),
            'elapsed_seconds': split.elapsedSeconds,
          },
      ],
      onConflict: 'bib,distance_km',
    );
  }

  Future<List<SplitRow>> fetchSplits(String bib) async {
    final cleanBib = bib.trim();
    if (!isEnabled || cleanBib.isEmpty) return const <SplitRow>[];
    final rows = await _sb
        .from('splits')
        .select()
        .eq('bib', cleanBib)
        .order('distance_km');
    return rows.map(SplitRow.fromRow).toList();
  }
}

/// Iznos jedne pozicije koju trkač "šalje" tokom trke.
class PositionTick {
  const PositionTick({
    required this.progress,
    required this.distanceKm,
    required this.pace,
  });

  final double progress;
  final double distanceKm;
  final String pace;
}

/// Izvor pozicija. Trenutno simulira kretanje po stazi, da demo radi bez
/// GPS dozvola; pravi GPS (`geolocator`) se priključuje kao druga
/// implementacija istog interfejsa.
class CourseSimulator {
  CourseSimulator({
    this.interval = const Duration(seconds: 3),
    this.startProgress = 0.673,
    this.stepPerTick = 0.011,
  });

  final Duration interval;
  final double startProgress;
  final double stepPerTick;

  Timer? _timer;
  double _progress = 0;

  bool get isRunning => _timer != null;

  /// Emituje novu poziciju na svakih [interval] dok se ne pređe cilj.
  void start({
    required RaceCourse course,
    required Duration Function() elapsed,
    required void Function(PositionTick tick) onTick,
  }) {
    stop();
    _progress = startProgress.clamp(0.0, 1.0);

    void emit() {
      final tick = PositionTick(
        progress: _progress,
        distanceKm: _progress * course.distanceKm,
        pace: _paceFor(course, elapsed()),
      );
      onTick(tick);
      if (_progress >= 1) {
        stop();
        return;
      }
      _progress = (_progress + stepPerTick).clamp(0.0, 1.0);
    }

    emit();
    _timer = Timer.periodic(interval, (_) => emit());
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
  }

  /// Tempo iz pređene distance i proteklog vremena (min:sec po km).
  /// Kada štoperica ne radi (demo), koristi se nominalni tempo trke.
  String _paceFor(RaceCourse course, Duration elapsed) {
    final km = _progress * course.distanceKm;
    if (km <= 0.2) return '—';
    final secondsPerKm = elapsed.inSeconds > 0 ? elapsed.inSeconds / km : 288.0;
    final minutes = secondsPerKm ~/ 60;
    final seconds = (secondsPerKm % 60).round();
    return '$minutes:${seconds.toString().padLeft(2, '0')} /km';
  }
}
