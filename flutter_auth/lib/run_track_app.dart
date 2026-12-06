import 'package:flutter/material.dart';
import 'dart:async';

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
  double _progress = 0.673;
  String _pace = '—';
  Duration _elapsed = Duration.zero;
  List<SplitRow> _splits = const [];
  StreamSubscription<List<LivePosition>>? _positionsSubscription;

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
      if (!_repo.isEnabled && profile.followedBibs.isNotEmpty) {
        setState(() {
          _trackedBibs = profile.followedBibs
              .map((bib) => <String, dynamic>{
                    'bib': bib,
                    'name': 'Trkač #$bib',
                    'dist': '0.0 km',
                    'pace': '—',
                    'loc': 'Čekam poziciju',
                    'bar': 0,
                  })
              .toList();
        });
      }
      if (profile.isRunner && profile.bib != null) {
        await _loadSplits(profile.bib!);
      }
      if (profile.isFan) _watchPositions();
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
      _trackedBibs = bibs
          .map((bib) => <String, dynamic>{
                'bib': bib,
                'name': 'Trkač #$bib',
                'dist': '0.0 km',
                'pace': '—',
                'loc': 'Čekam poziciju',
                'bar': 0,
              })
          .toList();
    });
  }

  void _watchPositions() {
    _positionsSubscription?.cancel();
    _positionsSubscription = _repo.watchPositions().listen((positions) {
      if (!mounted || _trackedBibs.isEmpty) return;
      final byBib = <String, LivePosition>{
        for (final position in positions) position.bib: position,
      };
      var changed = false;
      final updated = _trackedBibs.map((row) {
        final position = byBib['${row['bib']}'];
        if (position == null) return row;
        final distance = '${position.distanceKm.toStringAsFixed(1)} km';
        final location = position.isStale ? 'Čekam poziciju' : 'Lokacija uživo';
        final progress = (position.progress * 100).round();
        if (row['dist'] == distance &&
            row['pace'] == position.pace &&
            row['loc'] == location &&
            row['bar'] == progress) {
          return row;
        }
        changed = true;
        return <String, dynamic>{
          ...row,
          'dist': distance,
          'pace': position.pace,
          'loc': location,
          'bar': progress,
        };
      }).toList();
      if (changed) setState(() => _trackedBibs = updated);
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
    if (!_repo.isEnabled && profile.followedBibs.isNotEmpty) {
      setState(() {
        _trackedBibs = profile.followedBibs
            .map((bib) => <String, dynamic>{
                  'bib': bib,
                  'name': 'Trkač #$bib',
                  'dist': '0.0 km',
                  'pace': '—',
                  'loc': 'Čekam poziciju',
                  'bar': 0,
                })
            .toList();
      });
    }
    if (profile.isRunner &&
        profile.bib != null &&
        profile.bib!.trim().isNotEmpty) {
      _loadSplits(profile.bib!.trim());
    }
    if (profile.isFan) _watchPositions();
  }

  void _handleLogout() {
    _positionsSubscription?.cancel();
    _positionsSubscription = null;
    setState(() {
      _profile = null;
      _trackedBibs = [];
      _progress = 0.673;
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

  Future<void> _handleRemoveBib(String bib) async {
    if (_repo.isEnabled) {
      await _repo.removeFollow(bib);
      await _loadFollowedBibs();
    } else {
      setState(() {
        _trackedBibs.removeWhere((row) => '${row['bib']}' == bib);
      });
    }
    _showToast('Uklonjen BIB #$bib');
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

  Future<void> _handleFeedback(String category, String message) async {
    if (!_repo.isEnabled) {
      _showToast('Povratne informacije su sačuvane u demo režimu');
      return;
    }
    await _repo.saveFeedback(category: category, message: message);
    _showToast('Hvala — povratne informacije su poslati');
  }

  Future<void> _showFeedbackDialog() async {
    final controller = TextEditingController();
    var category = 'Greška';
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Povratne informacije'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    DropdownButtonFormField<String>(
                      initialValue: category,
                      items: const [
                        DropdownMenuItem(
                            value: 'Greška', child: Text('Greška')),
                        DropdownMenuItem(
                            value: 'Predlog', child: Text('Predlog')),
                        DropdownMenuItem(
                            value: 'Ostalo', child: Text('Ostalo')),
                      ],
                      onChanged: (value) {
                        if (value != null) {
                          setDialogState(() => category = value);
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: controller,
                      maxLines: 4,
                      maxLength: 500,
                      onChanged: (_) => setDialogState(() {}),
                      decoration: const InputDecoration(
                        labelText: 'Poruka',
                        hintText: 'Opiši problem ili predlog...',
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('Otkaži'),
                ),
                TextButton(
                  onPressed: controller.text.trim().isEmpty
                      ? null
                      : () {
                          Navigator.pop(dialogContext);
                          _handleFeedback(category, controller.text);
                        },
                  child: const Text('Pošalji'),
                ),
              ],
            );
          },
        );
      },
    );
    controller.dispose();
  }

  @override
  void dispose() {
    _positionsSubscription?.cancel();
    super.dispose();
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
              onRemoveBib: _handleRemoveBib,
            ),
          if (_showToastFlag)
            Positioned(
              top: 50,
              left: 0,
              right: 0,
              child: toast.ToastWidget(message: _toastMessage),
            ),
          if (_profile != null)
            Positioned(
              right: 16,
              bottom: 82,
              child: FloatingActionButton.small(
                heroTag: 'feedback',
                onPressed: _showFeedbackDialog,
                tooltip: 'Povratne informacije',
                child: const Icon(Icons.feedback_outlined),
              ),
            ),
        ],
      ),
    );
  }
}
