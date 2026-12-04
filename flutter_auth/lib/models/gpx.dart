import 'package:latlong2/latlong.dart';

/// Minimalni GPX parser (bez dodatnih paketa).
///
/// Čita `<trkpt lat=".." lon="..">` i `<rtept lat=".." lon="..">` u bilo kom
/// redosledu atributa i vraća listu koordinata. Visine i vremena se ignorišu —
/// za kartu je dovoljna geometrija.
List<LatLng> parseGpx(String xml) {
  final tag = RegExp(r'<(trkpt|rtept)\b([^>]*)>', caseSensitive: false);
  final latPattern = RegExp(r'lat\s*=\s*"([-+0-9.eE]+)"');
  final lonPattern = RegExp(r'lon\s*=\s*"([-+0-9.eE]+)"');

  final points = <LatLng>[];
  for (final match in tag.allMatches(xml)) {
    final attributes = match.group(2) ?? '';
    final lat = latPattern.firstMatch(attributes);
    final lon = lonPattern.firstMatch(attributes);
    if (lat == null || lon == null) continue;

    final latitude = double.tryParse(lat.group(1)!);
    final longitude = double.tryParse(lon.group(1)!);
    if (latitude == null || longitude == null) continue;
    if (latitude.abs() > 90 || longitude.abs() > 180) continue;

    points.add(LatLng(latitude, longitude));
  }
  return points;
}

/// Izbacuje tačke bliže od [minMeters] jedna drugoj.
///
/// Zvanični GPX ume da ima i po nekoliko hiljada tačaka; za prikaz na karti i
/// računanje pozicije dovoljna je rezolucija od par metara.
List<LatLng> simplifyTrack(List<LatLng> points, {double minMeters = 4}) {
  if (points.length < 3) return points;

  const distance = Distance();
  final kept = <LatLng>[points.first];
  for (final point in points.skip(1)) {
    if (distance.as(LengthUnit.Meter, kept.last, point) >= minMeters) {
      kept.add(point);
    }
  }
  if (kept.last != points.last) kept.add(points.last);
  return kept;
}

/// Dužina staze u kilometrima.
double trackLengthKm(List<LatLng> points) {
  if (points.length < 2) return 0;
  const distance = Distance();
  var total = 0.0;
  for (var i = 0; i < points.length - 1; i++) {
    total += distance.as(LengthUnit.Kilometer, points[i], points[i + 1]);
  }
  return total;
}
