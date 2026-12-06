import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../app_theme.dart';
import '../models/course.dart';

/// Trkač koji se prikazuje kao pin na karti.
class MapRunner {
  const MapRunner({
    required this.bib,
    required this.position,
    this.label,
  });

  final String bib;
  final LatLng position;
  final String? label;

  String get pinLabel => label ?? 'BIB #$bib';
}

/// Prava karta (OpenStreetMap) sa rutom staze, okrepama, fan zonama i trkačima.
class CourseMap extends StatelessWidget {
  const CourseMap({
    super.key,
    required this.course,
    this.height = 260,
    this.progress = 1.0,
    this.runners = const <MapRunner>[],
    this.selectedBib,
    this.selectedStop,
    this.onStopTap,
    this.onRunnerTap,
  });

  final RaceCourse course;
  final double height;

  /// 0..1 — koliko je rute pređeno (lime deo).
  final double progress;
  final List<MapRunner> runners;
  final String? selectedBib;
  final String? selectedStop;
  final ValueChanged<String?>? onStopTap;
  final ValueChanged<MapRunner>? onRunnerTap;

  @override
  Widget build(BuildContext context) {
    final bounds = LatLngBounds.fromPoints(course.framingPoints);
    final covered = routeUntil(course, progress);

    return Container(
      height: height,
      decoration: BoxDecoration(
        color: context.mapBg,
        border: Border.all(color: context.border),
        borderRadius: BorderRadius.circular(24),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned.fill(
            child: FlutterMap(
              // Nova staza = novi kadar; napredak ne pomera kameru.
              key: ValueKey('map:${course.id}'),
              options: MapOptions(
                initialCameraFit: CameraFit.bounds(
                  bounds: bounds,
                  padding: const EdgeInsets.all(26),
                ),
                interactionOptions: const InteractionOptions(
                  flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                ),
                backgroundColor: context.mapBg,
              ),
              children: [
                if (context.isDarkMode)
                  // Tamna karta: svetlina se obrne (OSM pločice su svetle),
                  // boje se izgube da podloga ne odvlači pažnju od rute.
                  ColorFiltered(
                    colorFilter: const ColorFilter.matrix(<double>[
                      -0.28, -0.72, -0.07, 0, 250, //
                      -0.28, -0.72, -0.07, 0, 250,
                      -0.28, -0.72, -0.07, 0, 250,
                      0, 0, 0, 1, 0,
                    ]),
                    child: _tiles(),
                  )
                else
                  _tiles(),
                PolylineLayer<Object>(
                  polylines: [
                    Polyline(
                      points: course.route,
                      strokeWidth: 3,
                      color: context.mapRouteMuted,
                    ),
                    if (covered.length > 1)
                      Polyline(
                        points: covered,
                        strokeWidth: 5,
                        color: AppColors.lime,
                        borderStrokeWidth: 0,
                      ),
                  ],
                ),
                MarkerLayer(
                  markers: [
                    for (final stop in course.allStops) _stopMarker(stop),
                    for (final runner in runners)
                      _marker(
                        point: runner.position,
                        width: 110,
                        height: 64,
                        child: _MapPin(
                          key: ValueKey('runner:${runner.bib}'),
                          label: runner.pinLabel,
                          kind: _PinKind.runner,
                          selected: selectedBib == runner.bib,
                          onTap: () => onRunnerTap?.call(runner),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          Positioned(
            left: 8,
            bottom: 6,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: context.bgCard.withValues(alpha: 0.82),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                '© OpenStreetMap',
                style: TextStyle(fontSize: 8, color: context.textMuted),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _tiles() {
    return TileLayer(
      urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
      userAgentPackageName: 'rs.beograd.runtrack',
    );
  }

  /// Okrepe su tačke (naziv se vidi tek kad se izaberu), pa im je hit-površina
  /// mala da ne prekriva susedne pinove.
  Marker _stopMarker(MapStop stop) {
    final showLabel = !stop.isAid || selectedStop == stop.label;
    return _marker(
      point: stop.point,
      width: showLabel ? 104 : 26,
      height: showLabel ? 64 : 26,
      child: _MapPin(
        key: ValueKey('pin:${stop.label}'),
        label: stop.pinLabel,
        kind: stop.isAid ? _PinKind.aid : _PinKind.fanZone,
        selected: selectedStop == stop.label,
        showLabel: showLabel,
        onTap: () =>
            onStopTap?.call(selectedStop == stop.label ? null : stop.label),
      ),
    );
  }

  Marker _marker({
    required LatLng point,
    required double width,
    required double height,
    required Widget child,
  }) {
    return Marker(
      point: point,
      width: width,
      height: height,
      alignment: Alignment.center,
      child: child,
    );
  }
}

enum _PinKind { aid, fanZone, runner }

class _MapPin extends StatelessWidget {
  const _MapPin({
    super.key,
    required this.label,
    required this.kind,
    required this.selected,
    required this.onTap,
    this.showLabel = true,
  });

  final String label;
  final _PinKind kind;
  final bool selected;
  final bool showLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isRunner = kind == _PinKind.runner;
    final baseSize = isRunner ? 28.0 : (kind == _PinKind.fanZone ? 16.0 : 12.0);
    final dotSize = selected ? baseSize + 6 : baseSize;
    final labelColor = switch (kind) {
      _PinKind.runner => AppColors.lime,
      _PinKind.fanZone => context.textMain,
      _PinKind.aid => context.textMain,
    };

    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        // Dodir prima samo vidljivi pin (tačka/naziv), ne cela nevidljiva
        // površina markera — inače susedni pinovi kradu tap.
        behavior: HitTestBehavior.deferToChild,
        child: Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              width: dotSize,
              height: dotSize,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isRunner
                    ? AppColors.lime.withValues(alpha: 0.22)
                    : (kind == _PinKind.fanZone ? AppColors.lime : context.bgCard),
                border: Border.all(
                  color: kind == _PinKind.aid ? AppColors.lime : AppColors.lime,
                  width: isRunner ? 2 : 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.lime.withValues(alpha: selected ? 0.45 : 0.18),
                    blurRadius: selected ? 16 : 8,
                  ),
                ],
              ),
              child: isRunner
                  ? const Icon(Icons.person, size: 12, color: AppColors.lime)
                  : null,
            ),
            if (showLabel)
              Align(
                alignment: Alignment.topCenter,
                child: Padding(
                  padding: EdgeInsets.only(top: isRunner ? 36 : 28),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                    decoration: BoxDecoration(
                      color: context.bgCard.withValues(alpha: 0.88),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 8,
                        height: 1.15,
                        fontWeight: FontWeight.w700,
                        color: selected ? AppColors.lime : labelColor,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Horizontalni izbor staze — menja kartu koja se prikazuje ispod.
class CourseChips extends StatelessWidget {
  const CourseChips({
    super.key,
    required this.selected,
    required this.onSelect,
  });

  final RaceCourse selected;
  final ValueChanged<RaceCourse> onSelect;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final course in kCourses) ...[
            Semantics(
              button: true,
              selected: course.id == selected.id,
              label: '${course.label} ${course.distanceLabel}',
              child: GestureDetector(
                onTap: () => onSelect(course),
                behavior: HitTestBehavior.opaque,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color:
                        course.id == selected.id ? AppColors.lime : context.bgPill,
                    border: Border.all(
                      color: course.id == selected.id
                          ? AppColors.lime
                          : context.border,
                    ),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    course.label,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: course.id == selected.id
                          ? AppColors.limeDark
                          : context.textMuted,
                    ),
                  ),
                ),
              ),
            ),
            if (course.id != kCourses.last.id) const SizedBox(width: 8),
          ],
        ],
      ),
    );
  }
}
