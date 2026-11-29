import 'package:ethan_utils/ethan_utils.dart';

import 'weather_condition.dart';

/// Conditions right now, in the city's own clock and US units
/// (°F, mph, inches).
class const CurrentConditions({
  required final DateTime time,
  required final double temperature,
  required final double apparentTemperature,
  required final double dewPoint,
  required final int humidityPercent,
  required final int cloudCoverPercent,
  required final double windSpeed,
  required final double windGusts,
  required final int windDirectionDegrees,
  required final double pressureHectopascals,
  required final double visibilityFeet,
  required final double uvIndex,
  required final double precipitationInches,
  required final WeatherCondition condition,
  required final bool isDay,
}) {
  static const _feetPerMile = 5280;

  double get visibilityMiles => visibilityFeet / _feetPerMile;

  double get pressureInchesOfMercury => pressureHectopascals * 0.02953;

  /// Compass point the wind blows from, e.g. "NNE".
  String get windDirectionCompass {
    const compassPoints = [
      'N',
      'NNE',
      'NE',
      'ENE',
      'E',
      'ESE',
      'SE',
      'SSE',
      'S',
      'SSW',
      'SW',
      'WSW',
      'W',
      'WNW',
      'NW',
      'NNW',
    ];
    return compassPoints[((windDirectionDegrees % 360) / 22.5).round() % 16];
  }
}

class const HourlyForecast({
  required final DateTime time,
  required final double temperature,
  required final int precipitationProbabilityPercent,
  required final WeatherCondition condition,
  required final bool isDay,
});

class const DailyForecast({
  required final DateTime date,
  required final double high,
  required final double low,
  required final int precipitationProbabilityPercent,
  required final double precipitationInches,
  required final double uvIndexMax,
  required final DateTime sunrise,
  required final DateTime sunset,
  required final WeatherCondition condition,
});

/// Everything the city screen shows for one city.
///
/// Times are wall-clock in the city's timezone, so never compare them with the
/// device's `DateTime.now()`; use [current] `.time` as "now".
class const CityForecast({
  required final CurrentConditions current,
  required final List<HourlyForecast> hourly,
  required final List<DailyForecast> daily,
}) {
  factory fromJson(Map<String, dynamic> forecastJson) {
    final currentJson = forecastJson['current'] as Map<String, dynamic>;
    final hourlyJson = forecastJson['hourly'] as Map<String, dynamic>;
    final dailyJson = forecastJson['daily'] as Map<String, dynamic>;
    final currentTime = DateTime.parse(currentJson['time'] as String);
    final currentHour = DateTime(
      currentTime.year,
      currentTime.month,
      currentTime.day,
      currentTime.hour,
    );
    return CityForecast(
      current: CurrentConditions(
        time: currentTime,
        temperature: _number(currentJson['temperature_2m']),
        apparentTemperature: _number(currentJson['apparent_temperature']),
        dewPoint: _number(currentJson['dew_point_2m']),
        humidityPercent: _number(currentJson['relative_humidity_2m']).round(),
        cloudCoverPercent: _number(currentJson['cloud_cover']).round(),
        windSpeed: _number(currentJson['wind_speed_10m']),
        windGusts: _number(currentJson['wind_gusts_10m']),
        windDirectionDegrees: _number(currentJson['wind_direction_10m'])
            .round(),
        pressureHectopascals: _number(currentJson['pressure_msl']),
        visibilityFeet: _number(currentJson['visibility']),
        uvIndex: _number(currentJson['uv_index']),
        precipitationInches: _number(currentJson['precipitation']),
        condition: WeatherCondition.fromWmoCode(
          _number(currentJson['weather_code']).round(),
        ),
        isDay: currentJson['is_day'] == 1,
      ),
      hourly: [
        for (
          var index = 0;
          index < (hourlyJson['time'] as List).length;
          index++
        )
          if (!DateTime.parse((hourlyJson['time'] as List)[index] as String)
              .isBefore(currentHour))
            HourlyForecast(
              time: DateTime.parse(
                (hourlyJson['time'] as List)[index] as String,
              ),
              temperature: _number(
                (hourlyJson['temperature_2m'] as List)[index],
              ),
              precipitationProbabilityPercent: _number(
                (hourlyJson['precipitation_probability'] as List)[index],
              ).round(),
              condition: WeatherCondition.fromWmoCode(
                _number((hourlyJson['weather_code'] as List)[index]).round(),
              ),
              isDay: (hourlyJson['is_day'] as List)[index] == 1,
            ),
      ],
      daily: [
        for (var index = 0; index < (dailyJson['time'] as List).length; index++)
          DailyForecast(
            date: DateTime.parse((dailyJson['time'] as List)[index] as String),
            high: _number((dailyJson['temperature_2m_max'] as List)[index]),
            low: _number((dailyJson['temperature_2m_min'] as List)[index]),
            precipitationProbabilityPercent: _number(
              (dailyJson['precipitation_probability_max'] as List)[index],
            ).round(),
            precipitationInches: _number(
              (dailyJson['precipitation_sum'] as List)[index],
            ),
            uvIndexMax: _number((dailyJson['uv_index_max'] as List)[index]),
            sunrise: DateTime.parse(
              (dailyJson['sunrise'] as List)[index] as String,
            ),
            sunset: DateTime.parse(
              (dailyJson['sunset'] as List)[index] as String,
            ),
            condition: WeatherCondition.fromWmoCode(
              _number((dailyJson['weather_code'] as List)[index]).round(),
            ),
          ),
      ],
    );
  }

  /// Open-Meteo sends `null` for a variable a model does not cover; treat as 0.
  static double _number(Object? jsonValue) =>
      (jsonValue as num?)?.toDouble() ?? 0;

  /// Today's entry, the first of [daily].
  DailyForecast get today => daily.first;
}

/// One day of observed (reanalysis) weather.
class const HistoricalDay({
  required final DateTime date,
  required final double high,
  required final double low,
  required final double precipitationInches,
});

/// One hour of the portfolio trend: how it feels, the air temperature, and
/// what falls from or shows in the sky.
///
/// "Feels like" is Open-Meteo's apparent temperature, derived from air
/// temperature, humidity, wind, and solar radiation, so it is the temperature
/// a person would feel rather than a thermometer reading. Past hours carry
/// modeled values, future hours forecast values.
class const HourlyTrendReading({
  /// The instant, in the device's timezone.
  required final DateTime time,

  /// The hour of day on the city's own clock (0-23), which decides whether
  /// the hour counts as daytime or overnight for that city.
  required final int cityLocalHour,
  required final double feelsLikeTemperature,
  required final double temperature,

  /// Liquid-equivalent precipitation of any kind.
  required final double precipitationInches,

  /// Depth of new snow. Greater than zero only when it is snowing.
  required final double snowfallInches,

  /// Seconds of direct sunshine in this hour, 0 to 3600.
  required final double sunshineSeconds,
  required final bool isDay,
});

/// A city's past 7 days through next 7 days, boiled down for its row.
class const FortnightSummary({
  required final double totalPrecipitationInches,

  /// Average air temperature from 10am to 8pm city time.
  required final double averageDaytimeTemperature,

  /// Average air temperature from 8pm to 10am city time.
  required final double averageOvernightTemperature,

  /// Hours between sunrise and sunset with direct sunshine.
  required final double sunnyDaylightHours,

  /// Hours between sunrise and sunset without direct sunshine.
  required final double cloudyDaylightHours,
}) {
  static const _daytimeFirstHour = 10;
  static const _daytimeEndHour = 20;
  static const _fortnightHalf = Duration(days: 7);

  /// Summarizes the readings within 7 days either side of [now].
  factory from(List<HourlyTrendReading> readings, DateTime now) {
    final fortnight = readings
        .where(
          (reading) =>
              !reading.time.isBefore(now.subtract(_fortnightHalf)) &&
              reading.time.isBefore(now.add(_fortnightHalf)),
        )
        .toList();
    final warmHours = fortnight
        .where(
          (reading) =>
              reading.cityLocalHour >= _daytimeFirstHour &&
              reading.cityLocalHour < _daytimeEndHour,
        )
        .toList();
    final overnightHours = fortnight
        .where((reading) => !warmHours.contains(reading))
        .toList();
    final daylightHours = fortnight.where((reading) => reading.isDay).toList();
    final double sunnyHours = daylightHours.sumBy(
      (reading) => reading.sunshineSeconds / 3600,
    );
    return FortnightSummary(
      totalPrecipitationInches: fortnight.sumBy(
        (reading) => reading.precipitationInches,
      ),
      averageDaytimeTemperature: warmHours.avgBy(
        (reading) => reading.temperature,
      ),
      averageOvernightTemperature: overnightHours.avgBy(
        (reading) => reading.temperature,
      ),
      sunnyDaylightHours: sunnyHours,
      cloudyDaylightHours: daylightHours.length - sunnyHours,
    );
  }
}
