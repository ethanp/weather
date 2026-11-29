import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:weather/model/city.dart';
import 'package:weather/model/city_forecast.dart';
import 'package:weather/model/weather_condition.dart';
import 'package:weather/services/open_meteo_client.dart';

String _fixture(String fixtureName) =>
    File('test/fixtures/$fixtureName').readAsStringSync();

OpenMeteoClient _clientRespondingWith(String fixtureName) => OpenMeteoClient(
  httpClient: MockClient(
    (request) async => http.Response(_fixture(fixtureName), 200),
  ),
);

const _chicago = City(
  id: 4887398,
  name: 'Chicago',
  region: 'Illinois',
  country: 'United States',
  latitude: 41.85,
  longitude: -87.65,
);

void main() {
  test('city search returns places with region and country', () async {
    final cities = await _clientRespondingWith('chicago_search.json')
        .searchCities('Chicago');

    expect(cities.first.name, 'Chicago');
    expect(cities.first.locationCaption, 'Illinois, United States');
  });

  test('forecast has current conditions, upcoming hours, and days', () async {
    final forecast = await _clientRespondingWith('chicago_forecast.json')
        .fetchForecast(_chicago);

    expect(forecast.daily, hasLength(3));
    expect(forecast.hourly.first.time.hour, forecast.current.time.hour);
    expect(
      forecast.hourly.every(
        (hour) => !hour.time.isBefore(forecast.hourly.first.time),
      ),
      isTrue,
    );
    expect(forecast.current.humidityPercent, inInclusiveRange(0, 100));
    expect(forecast.current.visibilityMiles, inInclusiveRange(0, 100));
    expect(forecast.today.high, greaterThanOrEqualTo(forecast.today.low));
  });

  test('feels-like trend covers 15 days of hourly readings', () async {
    final readings = await _clientRespondingWith(
      'chicago_feels_like_trend.json',
    ).fetchFeelsLikeTrend(_chicago, pastDays: 7, forecastDays: 8);

    expect(readings, hasLength(15 * 24));
    expect(
      readings.every((reading) => reading.precipitationInches >= 0),
      isTrue,
    );
    expect(readings.every((reading) => reading.snowfallInches >= 0), isTrue);
    expect(readings.every((reading) => reading.cityLocalHour < 24), isTrue);

    final summary = FortnightSummary.from(readings, readings[7 * 24].time);
    expect(summary.totalPrecipitationInches, greaterThanOrEqualTo(0));
    expect(
      summary.sunnyDaylightHours + summary.cloudyDaylightHours,
      inInclusiveRange(14 * 6, 14 * 16),
    );
    expect(
      summary.averageDaytimeTemperature,
      greaterThan(summary.averageOvernightTemperature - 15),
    );
    expect(
      readings.last.time.difference(readings.first.time),
      const Duration(hours: 15 * 24 - 1),
    );
  });

  test('history skips days the archive has not filled in', () async {
    final history = await _clientRespondingWith('chicago_history.json')
        .fetchHistory(
          _chicago,
          firstDay: DateTime(2026, 11, 1),
          lastDay: DateTime(2026, 11, 10),
        );

    expect(history.first.date, DateTime(2026, 11, 1));
    expect(history.every((day) => day.high >= day.low), isTrue);
  });

  test('an API error surfaces the service reason', () async {
    final client = OpenMeteoClient(
      httpClient: MockClient(
        (request) async => http.Response(
          '{"error":true,"reason":"Latitude must be in range of -90 to 90."}',
          400,
        ),
      ),
    );

    expect(
      client.fetchForecast(_chicago),
      throwsA(
        isA<OpenMeteoException>().having(
          (exception) => exception.reason,
          'reason',
          contains('Latitude'),
        ),
      ),
    );
  });

  test('WMO codes group into conditions', () {
    expect(WeatherCondition.fromWmoCode(0), WeatherCondition.clear);
    expect(WeatherCondition.fromWmoCode(63), WeatherCondition.rain);
    expect(WeatherCondition.fromWmoCode(75), WeatherCondition.snow);
    expect(WeatherCondition.fromWmoCode(95), WeatherCondition.thunderstorm);
  });
}
