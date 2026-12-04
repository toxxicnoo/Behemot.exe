import 'package:flutter/services.dart';
import 'package:latlong2/latlong.dart';

import 'gpx.dart';

/// Tačka na stazi: okrepna stanica ili fan zona.
class MapStop {
  const MapStop({
    required this.label,
    required this.type,
    required this.point,
    required this.detail,
    this.short,
    this.km,
  });

  /// Naziv za karticu ispod mape.
  final String label;

  /// Kratki naziv na pinu (da ne prekriva kartu).
  final String? short;

  /// Stvarna geografska pozicija.
  final LatLng point;

  final String detail;

  /// Kilometraža na stazi, kada je poznata (okrepne stanice).
  final double? km;

  /// `aid` ili `fan`.
  final String type;

  String get pinLabel => short ?? label;

  bool get isAid => type == 'aid';
}

/// Jedna staza Beogradskog maratona, sa realnim koordinatama.
class RaceCourse {
  const RaceCourse({
    required this.id,
    required this.label,
    required this.distanceKm,
    required this.note,
    required this.route,
    required this.aidStations,
    required this.fanZones,
    this.fromGpx = false,
  });

  final String id;
  final String label;
  final double distanceKm;
  final String note;

  /// Ruta kao niz stvarnih koordinata.
  final List<LatLng> route;

  final List<MapStop> aidStations;
  final List<MapStop> fanZones;

  /// True kada je ruta učitana iz GPX fajla (zvanična staza).
  final bool fromGpx;

  String get distanceLabel => distanceKm == distanceKm.roundToDouble()
      ? '${distanceKm.toStringAsFixed(0)} km'
      : '${distanceKm.toStringAsFixed(1)} km';

  List<MapStop> get allStops => [...aidStations, ...fanZones];

  LatLng get start => route.first;
  LatLng get finish => route.last;

  /// Sve tačke koje treba da stanu u kadar mape.
  List<LatLng> get framingPoints => [
        ...route,
        ...allStops.map((stop) => stop.point),
      ];
}

/// Definicija staze: metapodaci + mesta okrepnih stanica i fan zona.
///
/// Ruta se ne čuva ovde — dolazi ili kao ugrađena aproksimacija ili iz GPX-a,
/// a sve ostalo (pozicije pinova) se izračuna iz nje.
class CourseSpec {
  const CourseSpec({
    required this.id,
    required this.label,
    required this.distanceKm,
    required this.note,
    required this.defaultRoute,
    required this.gpxAsset,
    this.aidStations = const [],
    this.fanZones = const [],
  });

  final String id;
  final String label;
  final double distanceKm;
  final String note;
  final List<LatLng> defaultRoute;
  final String gpxAsset;
  final List<({double km, String detail})> aidStations;
  final List<({double km, String label, String? short, String detail})> fanZones;

  RaceCourse toCourse(List<LatLng> route, {bool fromGpx = false}) {
    String kmLabel(double km) => km == km.roundToDouble()
        ? '${km.toStringAsFixed(0)} km'
        : '${km.toStringAsFixed(1)} km';

    LatLng pointAt(double km) =>
        pointAlongRoutePoints(route, (km / distanceKm).clamp(0.0, 1.0));

    return RaceCourse(
      id: id,
      label: label,
      distanceKm: distanceKm,
      note: note,
      route: route,
      fromGpx: fromGpx,
      aidStations: [
        for (final aid in aidStations)
          MapStop(
            label: 'Okrepna stanica ${kmLabel(aid.km)}',
            short: kmLabel(aid.km),
            point: pointAt(aid.km),
            detail: aid.detail,
            km: aid.km,
            type: 'aid',
          ),
      ],
      fanZones: [
        for (final zone in fanZones)
          MapStop(
            label: zone.label,
            short: zone.short,
            point: pointAt(zone.km),
            detail: zone.detail,
            km: zone.km,
            type: 'fan',
          ),
      ],
    );
  }
}

const Distance _geo = Distance();

/// Tačka na ruti na [t] (0..1), po pređenoj dužini rute.
LatLng pointAlongRoute(RaceCourse course, double t) =>
    pointAlongRoutePoints(course.route, t);

/// Isto, ali nad proizvoljnom listom koordinata.
LatLng pointAlongRoutePoints(List<LatLng> route, double t) {
  if (route.length < 2) return route.first;

  final clamped = t.clamp(0.0, 1.0);
  final segments = <double>[];
  var total = 0.0;
  for (var i = 0; i < route.length - 1; i++) {
    final length = _geo.as(LengthUnit.Kilometer, route[i], route[i + 1]);
    segments.add(length);
    total += length;
  }
  if (total <= 0) return route.first;

  var remaining = clamped * total;
  for (var i = 0; i < segments.length; i++) {
    if (remaining <= segments[i] || i == segments.length - 1) {
      final fraction =
          segments[i] <= 0 ? 0.0 : (remaining / segments[i]).clamp(0.0, 1.0);
      return LatLng(
        route[i].latitude + (route[i + 1].latitude - route[i].latitude) * fraction,
        route[i].longitude + (route[i + 1].longitude - route[i].longitude) * fraction,
      );
    }
    remaining -= segments[i];
  }
  return route.last;
}

/// Deo rute do [t], kao lista tačaka (za obojeni deo linije).
List<LatLng> routeUntil(RaceCourse course, double t, {int steps = 48}) {
  final clamped = t.clamp(0.0, 1.0);
  if (clamped <= 0) return [course.route.first];
  return [
    for (var i = 0; i <= steps; i++) pointAlongRoute(course, clamped * i / steps),
  ];
}

/// Ukupna dužina nacrtane rute u kilometrima.
double routeLengthKm(RaceCourse course) => trackLengthKm(course.route);

/// Rastojanje u kilometrima između dve koordinate.
double kmBetween(LatLng a, LatLng b) => _geo.as(LengthUnit.Kilometer, a, b);

// ---------------------------------------------------------------------------
// Definicije staza
// ---------------------------------------------------------------------------

final CourseSpec _specHalf = CourseSpec(
  id: 'half',
  label: 'Polumaraton',
  distanceKm: 21.1,
  note: 'Start i cilj kod Brankovog mosta. Okrepa na 5, 10, 15 i 19 km.',
  gpxAsset: 'assets/gpx/polumaraton.gpx',
  defaultRoute: const [
    LatLng(44.8153, 20.4510),
    LatLng(44.8138, 20.4576),
    LatLng(44.8140, 20.4600),
    LatLng(44.8110, 20.4640),
    LatLng(44.8055, 20.4660),
    LatLng(44.7975, 20.4670),
    LatLng(44.7885, 20.4560),
    LatLng(44.7825, 20.4400),
    LatLng(44.7830, 20.4260),
    LatLng(44.7895, 20.4205),
    LatLng(44.7937, 20.4266),
    LatLng(44.8020, 20.4230),
    LatLng(44.8100, 20.4120),
    LatLng(44.8148, 20.4250),
    LatLng(44.8162, 20.4430),
    LatLng(44.8153, 20.4510),
  ],
  aidStations: const [
    (km: 5.0, detail: 'Voda, izotonik, banane i gelovi.'),
    (km: 10.0, detail: 'Voda, izotonik, sunđeri sa hladnom vodom.'),
    (km: 15.0, detail: 'Voda, izotonik, banane, medicinski punkt.'),
    (km: 19.0, detail: 'Poslednja okrepa: voda i izotonik do cilja.'),
  ],
  fanZones: const [
    (
      km: 0.0,
      label: 'Fan zona Start/Cilj',
      short: 'Start/Cilj',
      detail: 'Pojas za pejsmejkere, foto tačka i tabla sa rezultatima.',
    ),
    (
      km: 2.6,
      label: 'Fan zona Terazije',
      short: 'Terazije',
      detail: 'Muzika, navijanje i semafor sa prolaznim vremenima. 09:00–14:00.',
    ),
    (
      km: 13.0,
      label: 'Fan zona Most na Adi',
      short: 'Most na Adi',
      detail: 'Ritam zona sa bubnjarima i razglasom. 10:00–13:30.',
    ),
  ],
);

final CourseSpec _specFull = CourseSpec(
  id: 'full',
  label: 'Maraton',
  distanceKm: 42.195,
  note: 'Dva kruga: Novi Beograd, Ada i povratak na Terazije.',
  gpxAsset: 'assets/gpx/maraton.gpx',
  defaultRoute: const [
    LatLng(44.8153, 20.4510),
    LatLng(44.8140, 20.4600),
    LatLng(44.8055, 20.4660),
    LatLng(44.7975, 20.4670),
    LatLng(44.7885, 20.4560),
    LatLng(44.7825, 20.4400),
    LatLng(44.7895, 20.4205),
    LatLng(44.7937, 20.4266),
    LatLng(44.8020, 20.4230),
    LatLng(44.8100, 20.4120),
    LatLng(44.8250, 20.4080),
    LatLng(44.8450, 20.4100),
    LatLng(44.8330, 20.4300),
    LatLng(44.8162, 20.4430),
    LatLng(44.8230, 20.4500),
    LatLng(44.8200, 20.4640),
    LatLng(44.8140, 20.4600),
    LatLng(44.8153, 20.4510),
  ],
  aidStations: const [
    (km: 5.0, detail: 'Voda i izotonik. Prvi medicinski punkt.'),
    (km: 15.0, detail: 'Voda, gelovi, banane i hladni sunđeri.'),
    (km: 25.0, detail: 'Voda, izotonik, voće i kolači.'),
    (km: 35.0, detail: 'Poslednja velika okrepa. Medicinski punkt na pozivu.'),
  ],
  fanZones: const [
    (
      km: 6.5,
      label: 'Fan zona Slavija',
      short: 'Slavija',
      detail: 'Navijački pojas sa semaforom za 30. km.',
    ),
    (
      km: 27.0,
      label: 'Fan zona Zemunski kej',
      short: 'Zemun kej',
      detail: 'Ritam zona i razglas, hladovina uz reku.',
    ),
    (
      km: 38.0,
      label: 'Fan zona Ada',
      short: 'Ada',
      detail: 'Fan zona na 38. km, poslednji pozdrav pre cilja.',
    ),
  ],
);

final CourseSpec _specTen = CourseSpec(
  id: 'ten',
  label: '10 km',
  distanceKm: 10,
  note: 'Kratki krug kroz centar: Kalemegdan, Dorćol, Terazije.',
  gpxAsset: 'assets/gpx/10km.gpx',
  defaultRoute: const [
    LatLng(44.8230, 20.4500),
    LatLng(44.8188, 20.4556),
    LatLng(44.8140, 20.4600),
    LatLng(44.8080, 20.4700),
    LatLng(44.8055, 20.4660),
    LatLng(44.8110, 20.4640),
    LatLng(44.8150, 20.4720),
    LatLng(44.8200, 20.4640),
    LatLng(44.8230, 20.4500),
  ],
  aidStations: const [
    (km: 3.0, detail: 'Voda i izotonik.'),
    (km: 7.0, detail: 'Voda, izotonik i voće.'),
  ],
  fanZones: const [
    (
      km: 0.0,
      label: 'Fan zona Kalemegdan',
      short: 'Kalemegdan',
      detail: 'Start trke građana i navijački pojas.',
    ),
    (
      km: 5.0,
      label: 'Fan zona Dorćol',
      short: 'Dorćol',
      detail: 'Razglas i semafor na 5. km.',
    ),
  ],
);

final List<CourseSpec> _specs = [_specHalf, _specFull, _specTen];

// ---------------------------------------------------------------------------
// Aktivne staze (podrazumevano aproksimacija, GPX ih zameni pri pokretanju)
// ---------------------------------------------------------------------------

RaceCourse kHalfMarathon = _specHalf.toCourse(_specHalf.defaultRoute);
RaceCourse kFullMarathon = _specFull.toCourse(_specFull.defaultRoute);
RaceCourse kTenK = _specTen.toCourse(_specTen.defaultRoute);

List<RaceCourse> kCourses = [kHalfMarathon, kFullMarathon, kTenK];

RaceCourse courseById(String id) =>
    kCourses.firstWhere((course) => course.id == id, orElse: () => kHalfMarathon);

/// Učitava rute iz GPX fajlova (`assets/gpx/*.gpx`) i gradi staze.
///
/// Ako fajl ne postoji ili je neispravan, staza ostaje na ugrađenoj
/// aproksimaciji — aplikacija nikad ne ostaje bez mape.
abstract final class CourseStore {
  static bool _gpxBacked = false;

  /// True kada su sve tri staze učitane iz GPX-a.
  static bool get isGpxBacked => _gpxBacked;

  /// Vraća broj staza koje su stvarno učitane iz GPX-a.
  static Future<int> load({AssetBundle? bundle}) async {
    final assets = bundle ?? rootBundle;
    var loaded = 0;
    final built = <RaceCourse>[];

    for (final spec in _specs) {
      var route = spec.defaultRoute;
      var fromGpx = false;
      try {
        final xml = await assets.loadString(spec.gpxAsset);
        final parsed = simplifyTrack(parseGpx(xml));
        if (parsed.length > 1) {
          route = parsed;
          fromGpx = true;
          loaded++;
        }
      } catch (_) {
        // Nema fajla — ostaje aproksimacija.
      }
      built.add(spec.toCourse(route, fromGpx: fromGpx));
    }

    _gpxBacked = loaded == _specs.length;
    _apply(built);
    return loaded;
  }

  /// Vraća ugrađene aproksimacije (koriste ga testovi).
  static void reset() {
    _gpxBacked = false;
    _apply([for (final spec in _specs) spec.toCourse(spec.defaultRoute)]);
  }

  static void _apply(List<RaceCourse> courses) {
    kHalfMarathon = courses[0];
    kFullMarathon = courses[1];
    kTenK = courses[2];
    kCourses = List<RaceCourse>.unmodifiable(courses);
  }
}
