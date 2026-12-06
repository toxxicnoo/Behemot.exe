import 'package:flutter/material.dart';

import '../app_theme.dart';
import '../models/course.dart';
import '../services/race_repository.dart';
import '../services/weather_service.dart';
import '../widgets/bottom_nav.dart';
import '../widgets/course_map.dart';

class RunnerScreen extends StatefulWidget {
  const RunnerScreen({
    super.key,
    required this.bib,
    required this.onLogout,
    required this.showToast,
    this.trackedBibs = const [],
    this.onAddBib,
    this.progress = 0.0,
    this.pace = '—',
    this.elapsed = Duration.zero,
    this.splits = const <SplitRow>[],
    this.onSaveSplits,
    required this.onSosPressed,
    required this.course,
    this.weather,
  });

  final String bib;
  final VoidCallback onLogout;
  final void Function(String message) showToast;
  final List<Map<String, dynamic>> trackedBibs;
  final void Function(String bib, String name)? onAddBib;

  /// Vreme na stazi.
  final WeatherData? weather;

  /// Gde je trkač na stazi (0..1) — dolazi iz baze/simulatora.
  final double progress;
  final String pace;
  final Duration elapsed;
  final List<SplitRow> splits;
  final Future<void> Function()? onSaveSplits;
  final VoidCallback onSosPressed;

  /// Izabrana staza/disciplina (10 km, polumaraton, maraton).
  final RaceCourse course;

  double get coveredKm => progress * course.distanceKm;

  @override
  State<RunnerScreen> createState() => _RunnerScreenState();
}

class _RunnerScreenState extends State<RunnerScreen> {
  static const List<String> _tabIds = ['home', 'map', 'splits'];

  static const List<BottomNavItem> _tabs = [
    BottomNavItem(
      icon: Icons.dashboard_outlined,
      activeIcon: Icons.dashboard,
      label: 'Pregled',
    ),
    BottomNavItem(
      icon: Icons.map_outlined,
      activeIcon: Icons.map,
      label: 'Mapa',
    ),
    BottomNavItem(
      icon: Icons.timelapse_outlined,
      activeIcon: Icons.timelapse,
      label: 'Prolazna',
    ),
  ];

  String _tab = 'home';
  WeatherData? _fetchedWeather;
  final WeatherService _weatherService = WeatherService();
  bool _weatherFailed = false;
  int get _tabIndex {
    final index = _tabIds.indexOf(_tab);
    return index < 0 ? 0 : index;
  }
  @override
  void initState() {
    super.initState();
    if (widget.weather == null) {
      _loadWeather();
    }
  }

  Future<void> _loadWeather() async {
    try {
      final data = await _weatherService.getCurrentWeather(location: 'Beograd');
      if (!mounted) return;
      setState(() => _fetchedWeather = data);
    } on WeatherServiceException {
      if (!mounted) return;
      setState(() => _weatherFailed = true);
    }
  }

  @override
  void dispose() {
    _weatherService.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _AppTop(bib: widget.bib, coveredKm: widget.coveredKm, course: widget.course, onSosPressed: widget.onSosPressed, onLogout: widget.onLogout),
        const SizedBox(height: 10),
        _WeatherCard(
          weather: widget.weather ?? _fetchedWeather,
          failed: _weatherFailed,
        ),
        const SizedBox(height: 10),
        _CountdownRow(elapsed: widget.elapsed),
        const SizedBox(height: 10),
        Expanded(child: _tabContent()),
        BottomNav(
          items: _tabs,
          activeIndex: _tabIndex,
          onSelect: (index) => setState(() => _tab = _tabIds[index]),
        ),
      ],
    );
  }

  Widget _tabContent() {
    switch (_tab) {
      case 'map':
        return _MapTab(progress: widget.progress, bib: widget.bib, course: widget.course);
      case 'splits':
        return _SplitsTab(
          splits: widget.splits,
          coveredKm: widget.coveredKm,
          pace: widget.pace,
          onSave: widget.onSaveSplits,
          course: widget.course,
        );
      case 'home':
        return _HomeTab(
          coveredKm: widget.coveredKm,
          pace: widget.pace,
          elapsed: widget.elapsed,
          course: widget.course,
          onSosPressed: widget.onSosPressed,
        );
      default:
        return _HomeTab(
          coveredKm: widget.coveredKm,
          pace: widget.pace,
          elapsed: widget.elapsed,
          course: widget.course,
          onSosPressed: widget.onSosPressed,
        );
    }
  }
}

class _AppTop extends StatelessWidget {
  const _AppTop({required this.bib, required this.coveredKm, required this.course, required this.onSosPressed, required this.onLogout});

  final String bib;
  final double coveredKm;
  final RaceCourse course;
  final VoidCallback onSosPressed;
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
                  'Moja Trka',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.02,
                      ),
                ),
                const SizedBox(height: 2),
                Text(
                  'BIB #$bib · ${coveredKm.toStringAsFixed(1)} km · ${course.label}',
                  style: TextStyle(
                    fontSize: 11,
                    color: context.textMuted,
                    fontFamily: 'JetBrains Mono',
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: AppColors.lime,
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Text(
              'AKTIVNO',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: AppColors.limeDark,
              ),
            ),
          ),
          const SizedBox(width: 10),
          _IconButtonMini(
            icon: Icons.share,
            onPressed: () => _showShareDialog(context),
          ),
          const SizedBox(width: 10),
          _IconButtonMini(
            icon: Icons.local_hospital,
            onPressed: () => _showSosDialog(context, onSosPressed),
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

void _showSosDialog(BuildContext context, VoidCallback onSosPressed) {
  showDialog(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('SOS · Pomoć na stazi'),
      content: const Text(
        'Šalje tvoju lokaciju i startni broj najbližoj medicinskoj ekipi.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Otkaži'),
        ),
        TextButton(
          onPressed: () {
            Navigator.of(context).pop();
            onSosPressed();
          },
          child: const Text('Pošalji SOS signal'),
        ),
      ],
    ),
  );
}

void _showShareDialog(BuildContext context) {
  showDialog(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Deli progres'),
      content: const Text(
        'Podeli svoj trenutni napredak na društvenim mrežama.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Otkaži'),
        ),
        TextButton(
          onPressed: () {
            Navigator.of(context).pop();
            // In production, this would open share sheet
          },
          child: const Text('Deli'),
        ),
      ],
    ),
  );
}

class _IconButtonMini extends StatelessWidget {
  const _IconButtonMini({required this.icon, required this.onPressed});

  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onPressed,
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: context.bgCard,
          border: Border.all(color: context.border),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, size: 16, color: context.textMain),
      ),
    );
  }
}

class _WeatherCard extends StatelessWidget {
  const _WeatherCard({required this.weather, required this.failed});

  final WeatherData? weather;
  final bool failed;

  @override
  Widget build(BuildContext context) {
    final data = weather;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 24),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.bgCard,
        border: Border.all(color: context.border),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Text(
            weather == null ? '--°' : data!.temperatureText,
            style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  weather != null
                      ? data!.detailsText
                      : failed
                          ? 'Prognoza nije dostupna'
                          : 'Učitavanje prognoze...',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: context.textMain,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  weather != null
                      ? data!.windText
                      : failed
                          ? 'Pokušajte ponovo kasnije'
                          : 'Molimo sačekajte trenutak',
                  style: TextStyle(fontSize: 11, color: context.textMuted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CountdownRow extends StatelessWidget {
  const _CountdownRow({required this.elapsed});

  final Duration elapsed;

  @override
  Widget build(BuildContext context) {
    final hours = elapsed.inHours;
    final minutes = elapsed.inMinutes % 60;
    final seconds = elapsed.inSeconds % 60;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 24),
      child: Row(
        children: [
          _CountdownItem(val: hours.toString().padLeft(2, '0'), lbl: 'Čas'),
          _CountdownItem(val: minutes.toString().padLeft(2, '0'), lbl: 'Min'),
          _CountdownItem(val: seconds.toString().padLeft(2, '0'), lbl: 'Sek'),
        ],
      ),
    );
  }
}

class _CountdownItem extends StatelessWidget {
  const _CountdownItem({required this.val, required this.lbl});

  final String val;
  final String lbl;
  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 4),
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
        decoration: BoxDecoration(
          color: context.bgPill,
          border: Border.all(color: context.border),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          children: [
            Text(val,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  fontFamily: 'JetBrains Mono',
                )),
            const SizedBox(height: 2),
            Text(lbl.toUpperCase(),
                style: TextStyle(fontSize: 9, color: context.textMuted)),
          ],
        ),
      ),
    );
  }
}

class _HomeTab extends StatelessWidget {
  const _HomeTab({
    required this.coveredKm,
    required this.pace,
    required this.elapsed,
    required this.course,
    required this.onSosPressed,
  });

  final double coveredKm;
  final String pace;
  final Duration elapsed;
  final RaceCourse course;
  final VoidCallback onSosPressed;

  @override
  Widget build(BuildContext context) {
    final nextAid = course.aidStations.firstWhere(
      (stop) => _stopKm(stop, course) > coveredKm,
      orElse: () => course.aidStations.last,
    );

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _LimeCard(
            kicker: 'PREĐENA DISTANCA',
            stat: coveredKm.toStringAsFixed(1),
            statUnit: 'km',
            note: coveredKm >= course.distanceKm
                ? 'Cilj je pređen — bravo!'
                : 'Sledeća okrepa (voda i voće) na ${_stopKm(nextAid, course).toStringAsFixed(1)} km',
          ),
          const SizedBox(height: 10),
          _StatsGrid(coveredKm: coveredKm, pace: pace, elapsed: elapsed, course: course),
          const SizedBox(height: 10),
          const _AidStationsCard(),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton(
              onPressed: () => _showSosDialog(context, onSosPressed),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.dangerSoft,
                foregroundColor: AppColors.danger,
                side: const BorderSide(color: AppColors.danger),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
              ),
              child: const Text('SOS · Pomoć na stazi',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
            ),
          ),
          const SizedBox(height: 90),
        ],
      ),
    );
  }
}
class _LimeCard extends StatelessWidget {
  const _LimeCard({
    required this.kicker,
    required this.stat,
    required this.statUnit,
    required this.note,
  });

  final String kicker;
  final String stat;
  final String statUnit;
  final String note;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.lime,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(kicker,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.05,
                color: AppColors.limeDark,
              )),
          const SizedBox(height: 8),
          Text.rich(
            TextSpan(
              text: stat,
              style: const TextStyle(
                fontSize: 44,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.03,
                fontFamily: 'JetBrains Mono',
                color: AppColors.limeDark,
              ),
              children: [
                TextSpan(
                  text: statUnit,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: AppColors.limeDark,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Text(note,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.limeDark.withValues(alpha: 0.9),
              )),
        ],
      ),
    );
  }
}

class _StatsGrid extends StatelessWidget {
  const _StatsGrid({
    required this.coveredKm,
    required this.pace,
    required this.elapsed,
    required this.course,
  });

  final double coveredKm;
  final String pace;
  final Duration elapsed;
  final RaceCourse course;

  @override
  Widget build(BuildContext context) {
    final estimate = _estimateFinish();

    return GridView(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
        childAspectRatio: 1.9,
      ),
      children: [
        _StatTile(
          lbl: 'Prosečan tempo',
          val: pace.replaceAll(' /km', ''),
          unit: '/km',
        ),
        _StatTile(lbl: 'Vreme trčanja', val: _clock(elapsed), unit: ''),
        _StatTile(
          lbl: 'Kalorija',
          val: (coveredKm * 65).round().toString(),
          unit: 'kcal',
        ),
        _StatTile(lbl: 'Procena cilja', val: estimate, unit: '', highlight: true),
      ],
    );
  }

  /// Procena cilja iz trenutnog tempa; crtica dok nema dovoljno podataka.
  String _estimateFinish() {
    if (coveredKm < 0.5 || elapsed.inSeconds == 0) return '—';
    final secondsPerKm = elapsed.inSeconds / coveredKm;
    final remaining = (course.distanceKm - coveredKm).clamp(0.0, 99.0);
    final total = elapsed.inSeconds + (remaining * secondsPerKm).round();
    return _clock(Duration(seconds: total));
  }

  String _clock(Duration duration) {
    if (duration.inSeconds <= 0) return '—';
    final hours = duration.inHours;
    final minutes = duration.inMinutes % 60;
    final seconds = duration.inSeconds % 60;
    final mm = minutes.toString().padLeft(2, '0');
    final ss = seconds.toString().padLeft(2, '0');
    return hours > 0 ? '$hours:$mm:$ss' : '$mm:$ss';
  }
}

/// Kilometraža okrepe — sada dolazi direktno iz modela staze.
double _stopKm(MapStop stop, RaceCourse course) =>
    (stop.km ?? 0).clamp(0.0, course.distanceKm);

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.lbl,
    required this.val,
    this.unit = '',
    this.highlight = false,
  });

  final String lbl;
  final String val;
  final String unit;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.bgCard,
        border: Border.all(color: context.border),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(lbl,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontSize: 10,
                  color: context.textMuted,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.05)),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text.rich(
              TextSpan(
                text: val,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: highlight ? AppColors.lime : context.textMain,
                  fontFamily: 'JetBrains Mono',
                ),
                children: [
                  if (unit.isNotEmpty)
                    TextSpan(
                      text: ' $unit',
                      style: TextStyle(fontSize: 12, color: context.textMuted),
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

class _AidStationsCard extends StatelessWidget {
  const _AidStationsCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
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
            children: [
              Expanded(
                child: Text('STANICE I PODRŠKA NA STAZI',
                    style: TextStyle(
                        fontSize: 12, fontWeight: FontWeight.w700, color: context.textMain)),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.lime.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Text('Aktuelno',
                    style: TextStyle(
                        fontSize: 9, fontWeight: FontWeight.w700, color: AppColors.lime)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const _ListItem(
              left: 'Okrepna stanica 15 km', right: 'Voda · Izotonik · Banane', mono: true),
          const _ListItem(left: 'Pejsmejker (1:40h)', right: '+120 m ispred', mono: true),
          const _ListItem(
              left: 'Medicinski punkt 15.2 km',
              right: 'Na pozivu',
              mono: true,
              last: true),
        ],
      ),
    );
  }
}

class _ListItem extends StatelessWidget {
  const _ListItem({
    required this.left,
    required this.right,
    this.mono = false,
    this.last = false,
  });

  final String left;
  final String right;
  final bool mono;
  final bool last;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(left, style: TextStyle(fontSize: 13, color: context.textMain)),
            ),
            const SizedBox(width: 12),
            Flexible(
              child: Text(right,
                  textAlign: TextAlign.end,
                  style: TextStyle(
                      fontSize: 13,
                      color: context.textMuted,
                      fontFamily: mono ? 'JetBrains Mono' : null)),
            ),
          ],
        ),
        if (!last) ...[
          const SizedBox(height: 10),
          Divider(color: context.border, height: 1),
        ],
      ],
    );
  }
}

class _MapTab extends StatefulWidget {
  const _MapTab({required this.progress, required this.bib, required this.course});

  final double progress;
  final String bib;
  final RaceCourse course;

  @override
  State<_MapTab> createState() => _MapTabState();
}

class _MapTabState extends State<_MapTab> {
  late RaceCourse _course;
  String? _selectedStop;

  @override
  void initState() {
    super.initState();
    _course = widget.course;
  }

  MapStop? get _stop {
    for (final stop in [..._course.aidStations, ..._course.fanZones]) {
      if (stop.label == _selectedStop) return stop;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final progress = widget.progress.clamp(0.0, 1.0);
    final coveredKm = progress * _course.distanceKm;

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
            }),
          ),
          const SizedBox(height: 12),
          CourseMap(
            course: _course,
            height: 272,
            progress: progress,
            runners: [
              MapRunner(
                bib: widget.bib,
                position: pointAlongRoute(_course, progress),
                label: 'TI',
              ),
            ],
            selectedBib: widget.bib,
            selectedStop: _selectedStop,
            onStopTap: (label) => setState(() => _selectedStop = label),
          ),
          const SizedBox(height: 12),
          _MapDetailCard(
            course: _course,
            stop: _stop,
            coveredKm: coveredKm,
            onReset: () => setState(() => _selectedStop = null),
          ),
        ],
      ),
    );
  }
}

class _MapDetailCard extends StatelessWidget {
  const _MapDetailCard({
    required this.course,
    required this.stop,
    required this.coveredKm,
    required this.onReset,
  });

  final RaceCourse course;
  final MapStop? stop;
  final double coveredKm;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    final selected = stop;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.bgCard,
        border: Border.all(
          color: selected == null ? context.border : AppColors.borderStrong,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.lime.withValues(alpha: 0.14),
              border: Border.all(color: AppColors.borderStrong),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              selected == null
                  ? 'MOJA LOKACIJA · ${coveredKm.toStringAsFixed(1)} KM'
                  : 'STAZA · ${course.label.toUpperCase()}',
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: AppColors.lime,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            selected?.label ?? 'Trenutna pozicija na stazi',
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            selected?.detail ??
                '${course.distanceLabel} · ${course.note} Klikni pin na mapi za okrepe i fan zone.',
            style: TextStyle(fontSize: 12, color: context.textMuted, height: 1.5),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Okrepe: ${course.aidStations.length} · Fan zone: ${course.fanZones.length}',
                  style: TextStyle(fontSize: 11, color: context.textMuted),
                ),
              ),
              const SizedBox(width: 8),
              _MiniBtn(label: 'Moja lokacija', onTap: onReset),
            ],
          ),
        ],
      ),
    );
  }
}

class _MiniBtn extends StatelessWidget {
  const _MiniBtn({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: context.bgCard,
          border: Border.all(color: context.border),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(label,
            style: TextStyle(
                fontSize: 11, fontWeight: FontWeight.w600, color: context.textMain)),
      ),
    );
  }
}

class _SplitsTab extends StatelessWidget {
  const _SplitsTab({
    required this.splits,
    required this.coveredKm,
    required this.pace,
    required this.onSave,
    required this.course,
  });

  final List<SplitRow> splits;
  final double coveredKm;
  final String pace;
  final Future<void> Function()? onSave;
  final RaceCourse course;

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
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('PROLAZNA VREMENA',
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: context.textMain)),
                    _MiniBtn(label: '⟳', onTap: () {}),
                  ],
                ),
                const SizedBox(height: 12),
                if (splits.isEmpty)
                  Text(
                    'Još nema sačuvanih prolaznih vremena. Dodirni „Sačuvaj prolazna vremena“ da zapišeš trenutno stanje na ${coveredKm.toStringAsFixed(1)} km (tempo $pace).',
                    style: TextStyle(
                      fontSize: 12,
                      color: context.textMuted,
                      height: 1.5,
                    ),
                  )
                else
                  for (var i = 0; i < splits.length; i++)
                    _SplitItem(
                      left: '${splits[i].distanceKm.toStringAsFixed(1)} km',
                      mid: 'Tempo ${splits[i].paceLabel}',
                      right: splits[i].elapsedLabel,
                      highlight: i == splits.length - 1,
                    ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton(
              onPressed: () => onSave?.call(),
              style: ElevatedButton.styleFrom(
                backgroundColor: context.bgPill,
                foregroundColor: context.textMain,
                side: BorderSide(color: context.border),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              child: const Text('Sačuvaj prolazna vremena',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton(
              onPressed: () => _showShareDialog(context),
              style: ElevatedButton.styleFrom(
                backgroundColor: context.bgPill,
                foregroundColor: context.textMain,
                side: BorderSide(color: context.border),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              child: const Text('Deli progres na društvenim mrežama',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
            ),
          ),
          const SizedBox(height: 90),
        ],
      ),
    );
  }
}

class _SplitItem extends StatelessWidget {
  const _SplitItem({
    required this.left,
    required this.mid,
    required this.right,
    this.highlight = false,
  });

  final String left;
  final String mid;
  final String right;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(left,
                  style: TextStyle(
                      fontSize: 13,
                      fontFamily: 'JetBrains Mono',
                      fontWeight: FontWeight.w700,
                      color: highlight ? AppColors.lime : context.textMain)),
            ),
            const SizedBox(width: 8),
            Text(mid, style: TextStyle(fontSize: 13, color: context.textMuted)),
            const SizedBox(width: 8),
            Text(right,
                style: TextStyle(
                    fontSize: 13,
                    fontFamily: 'JetBrains Mono',
                    fontWeight: FontWeight.w700,
                    color: context.textMain)),
          ],
        ),
        const SizedBox(height: 8),
        Divider(color: context.border, height: 1),
      ],
    );
  }
}
