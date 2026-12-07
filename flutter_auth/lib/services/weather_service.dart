import 'dart:async';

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
    // Demo podaci - menjaju se na osnovu trenutnog vremena dana
    final hour = DateTime.now().hour;
    final isNight = hour < 6 || hour >= 20;
    final isAfternoon = hour >= 12 && hour < 17;
    
    return WeatherData(
      temperature: isAfternoon ? 22 : (isNight ? 15 : 18),
      condition: isNight ? 'Vedro' : (isAfternoon ? 'Sunčano' : 'Delimično oblačno'),
      location: 'Beograd',
      windSpeed: 12,
      feelsLike: isAfternoon ? 24 : 16,
    );
  }
}

/// Servis za vremensku prognozu.
/// U demo režimu koristi simulirane podatke.
/// U produkciji može se povezati sa OpenWeatherMap ili sličnim API-jem.
class WeatherService {
  WeatherService({this.apiKey});

  /// API key za OpenWeatherMap (opciono).
  /// Ako nije prosleđen, koristi se demo režim.
  final String? apiKey;

  bool get isEnabled => apiKey != null && apiKey!.isNotEmpty;

  /// Trenutna vremenska prognoza za datu lokaciju.
  Future<WeatherData> getCurrentWeather({
    String location = 'Beograd',
  }) async {
    await Future.delayed(const Duration(milliseconds: 500));

    // TODO: Ovde naknadno dodaj pravi API poziv (npr. OpenWeatherMap / Open-Meteo)
    // i parsiraj podatke u WeatherData. Ako poziv ne uspe, vrati WeatherData.demo().
    return WeatherData.demo();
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
}
