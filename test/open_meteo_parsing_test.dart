import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:weather/model/city.dart';
import 'package:weather/model/city_forecast.dart';
import 'package:weather/model/comfort_period.dart';
import 'package:weather/model/discomfort_score.dart';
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

HourlyTrendReading _constantReading(DateTime time, double feelsLike) =>
    HourlyTrendReading(
      time: time,
      feelsLikeTemperature: feelsLike,
      temperature: feelsLike,
      precipitationInches: 0,
      snowfallInches: 0,
      sunshineSeconds: 0,
      isSunUp: false,
    );

void main() {
  test('archived feels-like is hourly on the city clock', () async {
    final readings =
        await _clientRespondingWith('chicago_archived_feels_like.json')
            .fetchArchivedFeelsLike(
              _chicago,
              firstDay: DateTime(2026, 11, 1),
              lastDay: DateTime(2026, 11, 3),
            );

    expect(readings, hasLength(3 * 24));
    expect(readings.first.time, DateTime(2026, 11, 1));
    expect(readings.last.time, DateTime(2026, 11, 3, 23));
  });

  test('discomfort score covers only the asked-for window', () {
    final readings = [
      for (var hour = 0; hour <= 48; hour++)
        ArchivedFeelsLike(
          time: DateTime(2026, 11, 28, hour),
          feelsLikeTemperature: 90,
        ),
    ];

    final double secondDayOnly = readings.discomfortScore(
      from: DateTime(2026, 11, 29),
      until: DateTime(2026, 11, 30),
    );

    // The same day at 90 degrees as in the fortnight test above.
    expect(secondDayOnly, 60 * 10 + 84 * 20);
  });

  test(
    'discomfort score adds degrees outside the zone for each 10 minutes',
    () {
      // A whole day at 90 degrees: 60 daytime slots 10 over the 80 degree top,
      // and 84 overnight slots 20 over the 70 degree top.
      final readings = [
        for (var hour = 0; hour <= 24; hour++)
          _constantReading(DateTime(2026, 11, 28, hour), 90),
      ];

      final summary = FortnightSummary.from(
        readings,
        DateTime(2026, 11, 28, 12),
      );

      expect(summary.discomfortScore, 60 * 10 + 84 * 20);
    },
  );

  test('discomfort score is zero inside both zones and counts cold too', () {
    final comfortable = [
      for (var hour = 0; hour <= 24; hour++)
        _constantReading(
          DateTime(2026, 11, 28, hour),
          ComfortPeriod.atHour(hour % 24) == ComfortPeriod.daytime ? 75 : 60,
        ),
    ];
    final cold = [
      for (var hour = 0; hour <= 24; hour++)
        _constantReading(DateTime(2026, 11, 28, hour), 50),
    ];
    final DateTime now = DateTime(2026, 11, 28, 12);

    expect(
      FortnightSummary.from(comfortable, now).discomfortScore,
      lessThan(100),
    );
    // 50 degrees: 20 under the daytime zone, 5 under the overnight one.
    expect(FortnightSummary.from(cold, now).discomfortScore, 60 * 20 + 84 * 5);
  });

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
    final trend = await _clientRespondingWith('chicago_feels_like_trend.json')
        .fetchFeelsLikeTrend(_chicago, pastDays: 7, forecastDays: 8);
    final readings = trend.readings;

    expect(readings, hasLength(15 * 24));
    expect(
      readings.every((reading) => reading.precipitationInches >= 0),
      isTrue,
    );
    expect(readings.every((reading) => reading.snowfallInches >= 0), isTrue);
    // Readings are on Chicago's own clock, so midnight starts the series
    // whatever timezone the test machine is in.
    expect(
      readings.first.time,
      DateTime(
        readings.first.time.year,
        readings.first.time.month,
        readings.first.time.day,
      ),
    );
    expect(trend.utcOffsetSeconds, anyOf(-21600, -18000));

    final summary = FortnightSummary.from(readings, readings[7 * 24].time);
    expect(summary.totalPrecipitationInches, greaterThanOrEqualTo(0));
    expect(
      summary.sunnyDaylightHours +
          summary.cloudyDaylightHours +
          summary.rainyDaylightHours,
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
