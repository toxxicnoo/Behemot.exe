import 'package:flutter/material.dart';

import 'auth_service.dart';
import 'models/course.dart';
import 'screens/auth_screen.dart';
import 'screens/fan_screen.dart';
import 'screens/runner_screen.dart';
import 'services/race_repository.dart';
import 'widgets/toast.dart' as toast;

class RunTrackApp extends StatefulWidget {
  const RunTrackApp({
    super.key,
    this.gateway,
    this.onSosPressed,
  });

  /// Test-only: Supabase replacement that doesn't hit the network.
  final AuthGateway? gateway;

  /// SOS callback from main.dart (or empty in demo/tests).
  final VoidCallback? onSosPressed;

  @override
  State<RunTrackApp> createState() => _RunTrackAppState();
}

class _RunTrackAppState extends State<RunTrackApp> {
  late final AuthGateway _auth = widget.gateway ?? SupabaseAuthGateway();
  late final RaceRepository _repo;

  AppProfile? _profile;
  List<Map<String, dynamic>> _trackedBibs = [];
  String _toastMessage = '';
  bool _showToastFlag = false;

  // Runner state
  double _progress = 0.0;
  String _pace = '—';
  Duration _elapsed = Duration.zero;
  List<SplitRow> _splits = const [];

  @override
  void initState() {
    super.initState();
    // Initialize repo with client from gateway or Supabase instance (if available)
    final client = widget.gateway?.client;
    try {
      _repo = RaceRepository(client: client);
    } catch (_) {
      // If Supabase is not initialized, create repo with null client (demo mode)
      _repo = RaceRepository(client: null);
    }
    _initProfile();
  }

  Future<void> _initProfile() async {
    final profile = _auth.currentProfile;
    if (profile != null) {
      setState(() {
        _profile = profile;
      });
      await _loadFollowedBibs();
      if (profile.isRunner && profile.bib != null) {
        await _loadSplits(profile.bib!);
      }
    }
  }

  Future<void> _loadSplits(String bib) async {
    if (!_repo.isEnabled) return;
    final splits = await _repo.fetchSplits(bib);
    setState(() {
      _splits = splits;
    });
  }

  Future<void> _loadFollowedBibs() async {
    if (!_repo.isEnabled) return;
    final bibs = await _repo.fetchMyFollows();
    // Convert to Map format for screens
    setState(() {
      _trackedBibs = bibs.map((bib) => <String, dynamic>{
        'bib': bib,
        'name': 'Trkač #$bib',
        'dist': '0.0 km',
        'pace': '—',
        'loc': 'Čekam poziciju',
        'bar': 0,
      }).toList();
    });
  }

  void _showToast(String message) {
    setState(() {
      _toastMessage = message;
      _showToastFlag = true;
    });
    Future.delayed(const Duration(seconds: 3), () {
      if (mounted) {
        setState(() => _showToastFlag = false);
      }
    });
  }

  void _handleAuthenticated(AppProfile profile) {
    setState(() {
      _profile = profile;
    });
    _loadFollowedBibs();
    if (profile.isRunner && profile.bib != null && profile.bib!.trim().isNotEmpty) {
      _loadSplits(profile.bib!.trim());
    }
  }

  void _handleLogout() {
    setState(() {
      _profile = null;
      _trackedBibs = [];
      _progress = 0.0;
      _pace = '—';
      _elapsed = Duration.zero;
      _splits = const [];
    });
    _auth.signOut();
  }

  void _handleSosPressed() {
    widget.onSosPressed?.call();
    _showToast('SOS signal poslat!');
  }

  Future<void> _handleAddBib(String bib, String name) async {
    if (_repo.isEnabled) {
      await _repo.addFollow(bib);
      await _loadFollowedBibs();
    } else {
      setState(() {
        _trackedBibs.add(<String, dynamic>{
          'bib': bib,
          'name': name,
          'dist': '0.0 km',
          'pace': '—',
          'loc': 'Čekam poziciju',
          'bar': 0,
        });
      });
    }
    _showToast('Dodat BIB #$bib');
  }

  Future<void> _handleSaveSplits() async {
    final cleanBib = _profile?.bib?.trim();
    if (_profile == null || cleanBib == null || cleanBib.isEmpty) {
      _showToast('Nema startnog broja (BIB) na profilu');
      return;
    }
    await _repo.saveSplits(
      bib: cleanBib,
      splits: [
        SplitRow(
          distanceKm: _progress * kHalfMarathon.distanceKm,
          elapsedSeconds: _elapsed.inSeconds,
        ),
      ],
    );
    _showToast('Prolazna vremena sačuvana');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          if (_profile == null)
            AuthScreen(
              onAuthenticated: _handleAuthenticated,
              showToast: _showToast,
              gateway: widget.gateway,
            )
          else if (_profile!.isRunner)
            RunnerScreen(
              bib: (_profile!.bib?.trim().isNotEmpty ?? false)
                  ? _profile!.bib!.trim()
                  : '—',
              onLogout: _handleLogout,
              showToast: _showToast,
              trackedBibs: _trackedBibs,
              onAddBib: _handleAddBib,
              progress: _progress,
              pace: _pace,
              elapsed: _elapsed,
              splits: _splits,
              onSaveSplits: _handleSaveSplits,
              onSosPressed: _handleSosPressed,
              course: kHalfMarathon,
            )
          else
            FanScreen(
              name: _profile!.displayName,
              onLogout: _handleLogout,
              showToast: _showToast,
              trackedBibs: _trackedBibs,
              onAddBib: _handleAddBib,
            ),
          if (_showToastFlag)
            Positioned(
              top: 50,
              left: 0,
              right: 0,
              child: toast.ToastWidget(message: _toastMessage),
            ),
        ],
      ),
    );
  }
}