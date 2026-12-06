import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

/// Vremenska prognoza za trku.
class WeatherData {
  const WeatherData({
    required this.temperature,
    required this.condition,
    required this.location,
    required this.windSpeed,
    required this.feelsLike,
  });

  final int temperature; // u Celzijusima
  final String condition; // npr. 'Sunčano', 'Oblačno', 'Kiša'
  final String location; // npr. 'Beograd'
  final int windSpeed; // km/h
  final int feelsLike; // osećajna temperatura

  /// Formatirani tekst za UI.
  String get temperatureText => '$temperature°';
  String get detailsText => '$location · $condition';
  String get windText => 'Vetar $windSpeed km/h · Osećaj $feelsLike°';

  factory WeatherData.demo() {
    final hour = DateTime.now().hour;
    final isNight = hour < 6 || hour >= 20;
    final isAfternoon = hour >= 12 && hour < 17;

    return WeatherData(
      temperature: isAfternoon ? 22 : (isNight ? 15 : 18),
      condition:
          isNight ? 'Vedro' : (isAfternoon ? 'Sunčano' : 'Delimično oblačno'),
      location: 'Beograd',
      windSpeed: 12,
      feelsLike: isAfternoon ? 24 : 16,
    );
  }
}

class WeatherServiceException implements Exception {
  const WeatherServiceException(this.message);

  final String message;

  @override
  String toString() => 'WeatherServiceException: $message';
}

/// Servis vremenske prognoze koji koristi besplatni Open-Meteo API.
class WeatherService {
  WeatherService({http.Client? client}) : _client = client ?? http.Client();

  static const _timeout = Duration(seconds: 10);
  final http.Client _client;

  /// Trenutna vremenska prognoza za datu lokaciju.
  Future<WeatherData> getCurrentWeather({
    String location = 'Beograd',
  }) async {
    final query = location.trim();
    if (query.isEmpty) {
      throw const WeatherServiceException('Lokacija ne može biti prazna.');
    }

    final results = await _getJson(
      Uri.https('geocoding-api.open-meteo.com', '/v1/search', {
        'name': query,
        'count': '1',
        'language': 'sr',
        'format': 'json',
      }),
    );
    final locations = results['results'];
    if (locations is! List || locations.isEmpty || locations.first is! Map) {
      throw WeatherServiceException('Lokacija "$query" nije pronađena.');
    }

    final place = Map<String, dynamic>.from(locations.first as Map);
    final latitude = place['latitude'];
    final longitude = place['longitude'];
    if (latitude is! num || longitude is! num) {
      throw const WeatherServiceException(
          'API nije vratio koordinate lokacije.');
    }

    final forecast = await _getJson(
      Uri.https('api.open-meteo.com', '/v1/forecast', {
        'latitude': latitude.toString(),
        'longitude': longitude.toString(),
        'current':
            'temperature_2m,apparent_temperature,weather_code,wind_speed_10m',
        'temperature_unit': 'celsius',
        'wind_speed_unit': 'kmh',
        'timezone': 'auto',
      }),
    );

    final current = forecast['current'];
    if (current is! Map) {
      throw const WeatherServiceException(
          'API nije vratio trenutne vremenske podatke.');
    }
    final currentWeather = Map<String, dynamic>.from(current);
    final temperature = currentWeather['temperature_2m'];
    final feelsLike = currentWeather['apparent_temperature'];
    final windSpeed = currentWeather['wind_speed_10m'];
    final weatherCode = currentWeather['weather_code'];
    if (temperature is! num ||
        feelsLike is! num ||
        windSpeed is! num ||
        weatherCode is! num) {
      throw const WeatherServiceException(
          'API je vratio nepotpune vremenske podatke.');
    }

    return WeatherData(
      temperature: temperature.round(),
      condition: _conditionFor(weatherCode.toInt()),
      location: place['name'] is String ? place['name'] as String : query,
      windSpeed: windSpeed.round(),
      feelsLike: feelsLike.round(),
    );
  }

  Future<Map<String, dynamic>> _getJson(Uri uri) async {
    late final http.Response response;
    try {
      response = await _client.get(uri).timeout(_timeout);
    } on TimeoutException {
      throw const WeatherServiceException(
          'Isteklo je vreme za odgovor vremenske prognoze.');
    } on http.ClientException catch (error) {
      throw WeatherServiceException(
          'Nije moguće povezati se sa vremenskim servisom: $error');
    }

    if (response.statusCode != 200) {
      throw WeatherServiceException(
        'Vremenski servis je vratio HTTP ${response.statusCode}.',
      );
    }

    try {
      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('Expected a JSON object');
      }
      return decoded;
    } on FormatException {
      throw const WeatherServiceException(
          'Vremenski servis je vratio neispravan odgovor.');
    }
  }

  static String _conditionFor(int code) {
    if (code == 0) return 'Vedro';
    if (code == 1) return 'Uglavnom vedro';
    if (code == 2) return 'Delimično oblačno';
    if (code == 3) return 'Oblačno';
    if (code == 45 || code == 48) return 'Magla';
    if (code >= 51 && code <= 57) return 'Rosulja';
    if (code >= 61 && code <= 67) return 'Kiša';
    if (code >= 71 && code <= 77) return 'Sneg';
    if (code >= 80 && code <= 82) return 'Pljuskovi';
    if (code == 85 || code == 86) return 'Snežni pljuskovi';
    if (code >= 95 && code <= 99) return 'Grmljavina';
    return 'Nepoznato';
  }

  /// Stream za real-time ažuriranje vremenske prognoze.
  /// Ažurira se svakih 10 minuta.
  Stream<WeatherData> watchWeather({
    String location = 'Beograd',
    Duration interval = const Duration(minutes: 10),
  }) async* {
    yield await getCurrentWeather(location: location);
    await for (final _ in Stream.periodic(interval)) {
      yield await getCurrentWeather(location: location);
    }
  }

  void close() => _client.close();
}
