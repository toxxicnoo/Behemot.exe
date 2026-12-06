import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

import 'package:flutter_auth/models/course.dart';
import 'package:flutter_auth/models/gpx.dart';

/// Bundle iz mape stringova — testira loader bez stvarnih fajlova.
class _StringBundle extends CachingAssetBundle {
  _StringBundle(this.files);

  final Map<String, String> files;

  @override
  Future<ByteData> load(String key) async {
    final value = files[key];
    if (value == null) throw Exception('Nema asset-a: $key');
    return ByteData.sublistView(Uint8List.fromList(utf8.encode(value)));
  }
}

String _gpx(List<LatLng> points) {
  final body = points
      .map((p) => '<trkpt lat="${p.latitude}" lon="${p.longitude}"></trkpt>')
      .join();
  return '<?xml version="1.0"?><gpx><trk><trkseg>$body</trkseg></trk></gpx>';
}

void main() {
  group('parseGpx', () {
    test('čita trkpt i rtept u bilo kom redosledu atributa', () {
      const xml = '''
        <gpx>
          <trk><trkseg>
            <trkpt lat="44.8153" lon="20.4510"/>
            <trkpt lon="20.4600" lat="44.8140"/>
          </trkseg></trk>
          <rte><rtept lat="44.8055" lon="20.4660"/></rte>
        </gpx>''';

      final points = parseGpx(xml);

      expect(points, hasLength(3));
      expect(points.first.latitude, closeTo(44.8153, 1e-9));
      expect(points[1].longitude, closeTo(20.4600, 1e-9));
      expect(points.last.longitude, closeTo(20.4660, 1e-9));
    });

    test('ignoriše neispravne i van granica', () {
      const xml = '''
        <gpx><trkseg>
          <trkpt lat="44.8" lon="20.4"/>
          <trkpt lat="999" lon="20.4"/>
          <trkpt lat="abc" lon="20.4"/>
        </trkseg></gpx>''';

      expect(parseGpx(xml), hasLength(1));
    });
  });

  group('simplifyTrack', () {
    test('izbacuje tačke bliže od 4 m, a zadržava kraj', () {
      final points = [
        const LatLng(44.8153, 20.4510),
        const LatLng(44.81531, 20.45100), // ~1 m
        const LatLng(44.8163, 20.4510), // ~110 m
        const LatLng(44.81635, 20.4510), // ~5 m od prethodne
      ];

      final simplified = simplifyTrack(points);

      expect(simplified.length, lessThan(points.length));
      expect(simplified.first, points.first);
      expect(simplified.last, points.last);
    });
  });

  group('CourseStore', () {
    tearDown(CourseStore.reset);

    test('GPX menja rutu, a okrepe ostaju na svojoj kilometraži', () async {
      final route = [
        const LatLng(44.8153, 20.4510),
        const LatLng(44.8250, 20.4600),
        const LatLng(44.8350, 20.4700),
        const LatLng(44.8450, 20.4800),
      ];
      final bundle = _StringBundle({
        'assets/gpx/polumaraton.gpx': _gpx(route),
        'assets/gpx/maraton.gpx': _gpx(route),
        'assets/gpx/10km.gpx': _gpx(route),
      });

      final loaded = await CourseStore.load(bundle: bundle);

      expect(loaded, 3);
      expect(CourseStore.isGpxBacked, isTrue);
      expect(kHalfMarathon.fromGpx, isTrue);
      expect(kHalfMarathon.route.first.latitude, closeTo(44.8153, 1e-9));
      // Okrepa na 5 km i dalje postoji i leži na novoj ruti.
      final aid = kHalfMarathon.aidStations.firstWhere((s) => s.km == 5);
      expect(aid.label, 'Okrepna stanica 5 km');
      expect(kmBetween(kHalfMarathon.route.first, aid.point), greaterThan(0.2));
    });

    test('bez GPX-a ostaje ugrađena aproksimacija', () async {
      final loaded = await CourseStore.load(bundle: _StringBundle({}));

      expect(loaded, 0);
      expect(CourseStore.isGpxBacked, isFalse);
      expect(kHalfMarathon.fromGpx, isFalse);
      expect(kHalfMarathon.route, hasLength(16));
      expect(courseById('full').label, 'Maraton');
    });
  });
}
