import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_theme.dart';
import '../models/course.dart';
import '../widgets/bottom_nav.dart';
import '../widgets/course_map.dart';

class FanScreen extends StatefulWidget {
  const FanScreen({
    super.key,
    required this.name,
    required this.onLogout,
    required this.showToast,
    this.trackedBibs = const [],
    this.onAddBib,
    this.onRemoveBib,
  });

  final String name;
  final VoidCallback onLogout;
  final void Function(String message) showToast;
  final List<Map<String, dynamic>> trackedBibs;

  /// Upisuje novo praćenje u bazu (tabela `follows`).
  final void Function(String bib, String name)? onAddBib;
  final void Function(String bib)? onRemoveBib;

  @override
  State<FanScreen> createState() => _FanScreenState();
}

class _FanScreenState extends State<FanScreen> {
  static const List<String> _tabIds = ['bib', 'map'];

  static const List<BottomNavItem> _tabs = [
    BottomNavItem(
      icon: Icons.people_outlined,
      activeIcon: Icons.people,
      label: 'Trkači (BIB)',
    ),
    BottomNavItem(
      icon: Icons.map_outlined,
      activeIcon: Icons.map,
      label: 'Mapa',
    ),
  ];

  String _tab = 'bib';
  final _bibController = TextEditingController();
  final List<BibRunner> _tracked = [];
  String? _selectedRunnerBibForMap;

  @override
  void initState() {
    super.initState();
    _tracked.addAll(widget.trackedBibs.map(BibRunner.fromMap));
  }

  @override
  void didUpdateWidget(covariant FanScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Realtime pozicije stižu kroz roditelja, pa lista mora da se uskladi.
    final incoming = widget.trackedBibs.map(BibRunner.fromMap).toList();
    if (_sameRunners(incoming)) return;
    _tracked
      ..clear()
      ..addAll(incoming);
  }

  bool _sameRunners(List<BibRunner> incoming) {
    if (incoming.length != _tracked.length) return false;
    for (var i = 0; i < incoming.length; i++) {
      final next = incoming[i];
      final current = _tracked[i];
      if (next.bib != current.bib ||
          next.dist != current.dist ||
          next.pace != current.pace ||
          next.loc != current.loc ||
          next.bar != current.bar) {
        return false;
      }
    }
    return true;
  }

  @override
  void dispose() {
    _bibController.dispose();
    super.dispose();
  }

  void _addBib() {
    final bib = _bibController.text.trim().replaceFirst('#', '');
    if (bib.isEmpty) {
      widget.showToast('Unesi BIB broj');
      return;
    }
    if (_tracked.any((r) => r.bib == bib)) {
      widget.showToast('Ovaj BIB već se prati');
      return;
    }
    final persist = widget.onAddBib;
    if (persist != null) {
      // Roditelj upisuje u `follows` i vraća osveženu listu.
      persist(bib, 'Trkač #$bib');
    } else {
      setState(() {
        _tracked.insert(
          0,
          BibRunner(
            bib: bib,
            name: 'Trkač #$bib',
            dist: '0.0 km',
            pace: '—',
            loc: 'Čekam poziciju',
            bar: 0,
          ),
        );
      });
      widget.showToast('Dodat BIB #$bib');
    }
    _bibController.clear();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _AppTop(name: widget.name, onLogout: widget.onLogout),
        const SizedBox(height: 10),
        Expanded(
          child: _tab == 'bib'
              ? _buildBibTab()
              : _MapTab(
                  runners: _tracked,
                  onSupport: _supportRunner,
                  selectedBibFromBibTab: _selectedRunnerBibForMap),
        ),
        BottomNav(
          items: _tabs,
          activeIndex: _tabIds.indexOf(_tab) < 0 ? 0 : _tabIds.indexOf(_tab),
          onSelect: (index) => setState(() => _tab = _tabIds[index]),
        ),
      ],
    );
  }

  Widget _buildBibTab() {
    return _BibTab(
      runners: _tracked,
      controller: _bibController,
      onAdd: _addBib,
      onMap: (runner) {
        setState(() {
          _tab = 'map';
          _selectedRunnerBibForMap = runner.bib;
        });
      },
      onSupport: _supportRunner,
      onRemove: (runner) {
        final remove = widget.onRemoveBib;
        if (remove != null) {
          remove(runner.bib);
        } else {
          setState(() {
            _tracked.removeWhere((item) => item.bib == runner.bib);
          });
          widget.showToast('Uklonjen BIB #${runner.bib}');
        }
      },
    );
  }

  void _supportRunner(BibRunner runner) =>
      widget.showToast('Podrška poslata za BIB #${runner.bib}');
}

class BibRunner {
  const BibRunner({
    required this.bib,
    required this.name,
    required this.dist,
    required this.pace,
    required this.loc,
    required this.bar,
  });

  factory BibRunner.fromMap(Map<String, dynamic> raw) {
    return BibRunner(
      bib: '${raw['bib']}',
      name: '${raw['name']}',
      dist: '${raw['dist']}',
      pace: '${raw['pace']}',
      loc: '${raw['loc']}',
      bar: (raw['bar'] as num?)?.toInt() ?? 0,
    );
  }

  final String bib;
  final String name;
  final String dist;
  final String pace;
  final String loc;
  final int bar;

  /// Napredak na stazi (0..1) — koristi se za poziciju pina na mapi.
  double get progress => (bar / 100).clamp(0.0, 1.0);
}

class _AppTop extends StatelessWidget {
  const _AppTop({required this.name, required this.onLogout});

  final String name;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 14),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Praćenje po BIB-u',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.02,
                      ),
                ),
                const SizedBox(height: 2),
                Text('Navijač · $name',
                    style: TextStyle(fontSize: 11, color: context.textMuted)),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: AppColors.lime,
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Text('FAN MODE',
                style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: AppColors.limeDark)),
          ),
          const SizedBox(width: 10),
          GestureDetector(
            onTap: onLogout,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: context.bgCard,
                border: Border.all(color: context.border),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.logout, size: 14, color: AppColors.lime),
                  const SizedBox(width: 4),
                  Text(
                    'Odjava',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppColors.lime,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BibTab extends StatelessWidget {
  const _BibTab({
    required this.runners,
    required this.controller,
    required this.onAdd,
    required this.onSupport,
    required this.onMap,
    required this.onRemove,
  });

  final List<BibRunner> runners;
  final TextEditingController controller;
  final VoidCallback onAdd;
  final void Function(BibRunner runner) onSupport;
  final void Function(BibRunner runner) onMap;
  final void Function(BibRunner runner) onRemove;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: context.bgCard,
              border: Border.all(color: context.border),
              borderRadius: BorderRadius.circular(22),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Dodaj trkača po BIB broju',
                    style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: context.textMuted,
                        letterSpacing: 0.05)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: controller,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly
                        ],
                        textInputAction: TextInputAction.done,
                        onSubmitted: (_) => onAdd(),
                        style: TextStyle(
                            fontSize: 14,
                            fontFamily: 'JetBrains Mono',
                            color: context.textMain),
                        decoration: InputDecoration(
                          hintText: 'Unesi BIB broj (npr. 1184)',
                          hintStyle: TextStyle(color: context.textMuted),
                          filled: true,
                          fillColor: context.bgCard,
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 13),
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(16),
                              borderSide: BorderSide.none),
                          enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(16),
                              borderSide: BorderSide(color: context.border)),
                          focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(16),
                              borderSide: const BorderSide(
                                  color: AppColors.lime, width: 1.5)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      height: 44,
                      child: ElevatedButton(
                        onPressed: onAdd,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.lime,
                          foregroundColor: AppColors.limeDark,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14)),
                          padding: const EdgeInsets.symmetric(horizontal: 18),
                        ),
                        child: const Text('+ Dodaj',
                            style: TextStyle(fontSize: 13)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          if (runners.isEmpty)
            _EmptyRunners()
          else
            for (final runner in runners)
              _BibCard(
                runner: runner,
                onMap: () => onMap(runner),
                onSupport: () => onSupport(runner),
                onRemove: () => onRemove(runner),
              ),
          const SizedBox(height: 90),
        ],
      ),
    );
  }
}

class _EmptyRunners extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: context.bgCard,
        border: Border.all(color: context.border),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Text(
        'Još ne pratiš nijednog trkača. Unesi BIB broj iznad.',
        style: TextStyle(fontSize: 12, color: context.textMuted, height: 1.5),
      ),
    );
  }
}

class _BibCard extends StatelessWidget {
  const _BibCard({
    required this.runner,
    required this.onMap,
    required this.onSupport,
    required this.onRemove,
  });

  final BibRunner runner;
  final VoidCallback onMap;
  final VoidCallback onSupport;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: context.bgCard,
        border: Border.all(color: context.border),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 9, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.lime.withValues(alpha: 0.14),
                        border: Border.all(color: AppColors.borderStrong),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text('BIB #${runner.bib}',
                          style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: AppColors.lime)),
                    ),
                    const SizedBox(height: 5),
                    Text(runner.name,
                        style: const TextStyle(
                            fontSize: 17, fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(runner.dist,
                      style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          fontFamily: 'JetBrains Mono')),
                  Text(runner.pace,
                      style: const TextStyle(
                          fontSize: 11, color: AppColors.danger)),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          _ProgressBar(percent: runner.bar),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(runner.loc,
                    style: TextStyle(fontSize: 12, color: context.textMuted)),
              ),
              _GhostLink(label: 'Prikaži na mapi →', onTap: onMap),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 40,
                  child: ElevatedButton(
                    onPressed: onSupport,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: context.bgPill,
                      foregroundColor: context.textMain,
                      side: BorderSide(color: context.border),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text(
                      'Pošalji podršku u slušalice',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                tooltip: 'Ukloni praćenje',
                onPressed: onRemove,
                icon: const Icon(Icons.delete_outline),
                color: AppColors.danger,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ProgressBar extends StatelessWidget {
  const _ProgressBar({required this.percent});

  final int percent;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 6,
      decoration: BoxDecoration(
        color: context.bgPill,
        borderRadius: BorderRadius.circular(999),
      ),
      child: FractionallySizedBox(
        alignment: Alignment.centerLeft,
        widthFactor: (percent.clamp(0, 100)) / 100,
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.lime,
            borderRadius: BorderRadius.circular(999),
          ),
        ),
      ),
    );
  }
}

class _GhostLink extends StatelessWidget {
  const _GhostLink({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Text(label,
          style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.lime)),
    );
  }
}

class _MapTab extends StatefulWidget {
  const _MapTab(
      {required this.runners,
      required this.onSupport,
      this.selectedBibFromBibTab});

  final List<BibRunner> runners;
  final ValueChanged<BibRunner> onSupport;
  final String? selectedBibFromBibTab;

  @override
  State<_MapTab> createState() => _MapTabState();
}

class _MapTabState extends State<_MapTab> {
  RaceCourse _course = kHalfMarathon;
  String? _selectedBib;
  String? _selectedStop;

  @override
  void initState() {
    super.initState();
    // If a runner was selected from the BIB tab, select them on the map
    if (widget.selectedBibFromBibTab != null) {
      _selectedBib = widget.selectedBibFromBibTab;
    }
  }

  List<MapStop> get _allStops => [..._course.fanZones, ..._course.aidStations];

  MapStop? get _stop {
    for (final stop in _allStops) {
      if (stop.label == _selectedStop) return stop;
    }
    return null;
  }

  BibRunner? get _runner {
    for (final runner in widget.runners) {
      if (runner.bib == _selectedBib) return runner;
    }
    return null;
  }

  void _pickRunner(String bib) => setState(() {
        _selectedBib = _selectedBib == bib ? null : bib;
        _selectedStop = null;
      });

  void _pickStop(String? label) => setState(() {
        _selectedStop = label;
        _selectedBib = null;
      });

  @override
  Widget build(BuildContext context) {
    final selectedRunner = _runner;

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CourseChips(
            selected: _course,
            onSelect: (course) => setState(() {
              _course = course;
              _selectedStop = null;
              _selectedBib = null;
            }),
          ),
          const SizedBox(height: 12),
          CourseMap(
            course: _course,
            height: 300,
            runners: [
              // Pozicija pina dolazi iz stvarnog napretka trkača (tabela `positions`).
              for (final runner in widget.runners)
                MapRunner(
                  bib: runner.bib,
                  position: pointAlongRoute(_course, runner.progress),
                  label: '#${runner.bib}',
                ),
            ],
            selectedBib: _selectedBib,
            selectedStop: _selectedStop,
            onRunnerTap: (runner) => _pickRunner(runner.bib),
            onStopTap: _pickStop,
          ),
          const SizedBox(height: 12),
          _FanMapDetail(
            course: _course,
            runner: selectedRunner,
            stop: _stop,
            onSupport: selectedRunner == null
                ? null
                : () => widget.onSupport(selectedRunner),
            onClose: () => _pickStop(null),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: context.bgCard,
              border: Border.all(color: context.border),
              borderRadius: BorderRadius.circular(22),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('DEŠAVANJA PO LOKACIJAMA',
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: context.textMain)),
                const SizedBox(height: 4),
                for (final stop in _allStops)
                  _ZoneRow(
                    stop: stop,
                    active: _selectedStop == stop.label,
                    onTap: () => _pickStop(
                        _selectedStop == stop.label ? null : stop.label),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 90),
        ],
      ),
    );
  }
}

class _FanMapDetail extends StatelessWidget {
  const _FanMapDetail({
    required this.course,
    required this.runner,
    required this.stop,
    required this.onSupport,
    required this.onClose,
  });

  final RaceCourse course;
  final BibRunner? runner;
  final MapStop? stop;
  final VoidCallback? onSupport;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final selectedRunner = runner;
    final selectedStop = stop;
    final hasSelection = selectedRunner != null || selectedStop != null;

    final badge = selectedRunner != null
        ? 'PRAĆENI TRKAČ · BIB #${selectedRunner.bib}'
        : selectedStop != null
            ? 'ZONA · ${course.label.toUpperCase()}'
            : 'MAPA · ${course.label.toUpperCase()}';

    final title =
        selectedRunner?.name ?? selectedStop?.label ?? 'Klikni pin na mapi';

    final body = selectedRunner != null
        ? '${selectedRunner.dist} · tempo ${selectedRunner.pace} · ${selectedRunner.loc}'
        : selectedStop?.detail ??
            '${course.note} Pinovi pokazuju okrepe, fan zone i trkače koje pratiš.';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.bgCard,
        border: Border.all(
          color: hasSelection ? AppColors.borderStrong : context.border,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Flexible(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.lime.withValues(alpha: 0.14),
                    border: Border.all(color: AppColors.borderStrong),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    badge,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: AppColors.lime,
                    ),
                  ),
                ),
              ),
              if (hasSelection) ...[
                const SizedBox(width: 10),
                _GhostLink(label: 'Zatvori', onTap: onClose),
              ],
            ],
          ),
          const SizedBox(height: 6),
          Text(title,
              style:
                  const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(body,
              style: TextStyle(
                  fontSize: 12, color: context.textMuted, height: 1.5)),
          if (selectedRunner != null) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 40,
              child: ElevatedButton(
                onPressed: onSupport,
                style: ElevatedButton.styleFrom(
                  backgroundColor: context.bgPill,
                  foregroundColor: context.textMain,
                  side: BorderSide(color: context.border),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
                child: const Text('Pošalji podršku u slušalice',
                    style:
                        TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ZoneRow extends StatelessWidget {
  const _ZoneRow(
      {required this.stop, required this.active, required this.onTap});

  final MapStop stop;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        margin: const EdgeInsets.only(top: 8),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: active
              ? AppColors.lime.withValues(alpha: 0.10)
              : Colors.transparent,
          border: Border.all(
            color: active ? AppColors.borderStrong : Colors.transparent,
          ),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    stop.label,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: active ? AppColors.lime : context.textMain,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    stop.detail,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11, color: context.textMuted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(Icons.chevron_right, size: 16, color: context.textMuted),
          ],
        ),
      ),
    );
  }
}
