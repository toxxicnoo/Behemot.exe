import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:flutter_auth/services/weather_service.dart';

void main() {
  test('geocodes the requested location and maps current weather', () async {
    final requests = <Uri>[];
    final client = MockClient((request) async {
      requests.add(request.url);
      if (request.url.host == 'geocoding-api.open-meteo.com') {
        return http.Response(
          jsonEncode({
            'results': [
              {'name': 'Beograd', 'latitude': 44.8, 'longitude': 20.4}
            ],
          }),
          200,
        );
      }

      return http.Response(
        jsonEncode({
          'current': {
            'temperature_2m': 18.6,
            'apparent_temperature': 17.2,
            'weather_code': 61,
            'wind_speed_10m': 12.4,
          },
        }),
        200,
      );
    });
    final service = WeatherService(client: client);
    addTearDown(service.close);

    final weather = await service.getCurrentWeather(location: 'Beograd');

    expect(requests, hasLength(2));
    expect(requests.first.queryParameters['name'], 'Beograd');
    expect(requests.last.queryParameters['wind_speed_unit'], 'kmh');
    expect(weather.temperature, 19);
    expect(weather.feelsLike, 17);
    expect(weather.windSpeed, 12);
    expect(weather.condition, 'Kiša');
    expect(weather.location, 'Beograd');
  });

  test('reports API failures instead of returning demo weather', () async {
    final service = WeatherService(
      client: MockClient((_) async => http.Response('unavailable', 503)),
    );
    addTearDown(service.close);

    await expectLater(
      service.getCurrentWeather(),
      throwsA(isA<WeatherServiceException>()),
    );
  });

  test('rejects an empty location without making a request', () async {
    var requested = false;
    final service = WeatherService(
      client: MockClient((_) async {
        requested = true;
        return http.Response('{}', 200);
      }),
    );
    addTearDown(service.close);

    await expectLater(
      service.getCurrentWeather(location: '  '),
      throwsA(isA<WeatherServiceException>()),
    );
    expect(requested, isFalse);
  });
}
