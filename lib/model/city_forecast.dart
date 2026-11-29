import 'package:ethan_utils/ethan_utils.dart';

import 'comfort_period.dart';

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
  /// The wall-clock time on the city's own clock. The [DateTime]'s zone is
  /// meaningless: two cities' readings with the same [time] are hours apart in
  /// real time. That is the point, since the portfolio chart lines up every
  /// city's day and night.
  required final DateTime time,
  required final double feelsLikeTemperature,
  required final double temperature,

  /// Liquid-equivalent precipitation of any kind.
  required final double precipitationInches,

  /// Depth of new snow. Greater than zero only when it is snowing.
  required final double snowfallInches,

  /// Seconds of direct sunshine in this hour, 0 to 3600.
  required final double sunshineSeconds,

  /// Whether the sun is above the horizon, which is not [isDaytime].
  required final bool isSunUp,
}) {
  /// Hourly liquid-equivalent precipitation below this is drizzle too light to
  /// count as rain. Snow counts: this is any precipitation.
  static const _minRainingInches = 0.01;

  bool get isRaining => precipitationInches >= _minRainingInches;

  /// Whether this hour is daytime on the city's own clock.
  bool get isDaytime =>
      ComfortPeriod.atHour(time.hour) == ComfortPeriod.daytime;
}

/// A city's hourly trend: readings on its own wall clock, plus the clock's
/// offset from UTC to say what time it was there when the trend was fetched.
class const CityTrend({
  required final List<HourlyTrendReading> readings,
  required final int utcOffsetSeconds,

  /// When the trend was fetched. "Now" for this trend is this moment, so the
  /// readings and the clock they are compared with always belong together.
  required final DateTime fetchedAtUtc,
}) {
  /// What the clock in the city read when the trend was fetched.
  DateTime get wallClockNow {
    final DateTime shifted = fetchedAtUtc.add(
      Duration(seconds: utcOffsetSeconds),
    );
    return DateTime(
      shifted.year,
      shifted.month,
      shifted.day,
      shifted.hour,
      shifted.minute,
    );
  }

  /// The reading nearest to [wallClockNow].
  HourlyTrendReading get readingNow {
    final DateTime now = wallClockNow;
    return readings.reduce(
      (closest, reading) =>
          reading.time.difference(now).abs() <
              closest.time.difference(now).abs()
          ? reading
          : closest,
    );
  }

  FortnightSummary get fortnightSummary =>
      FortnightSummary.from(readings, wallClockNow);
}

/// A city's past 7 days through next 7 days, boiled down for its row.
class const FortnightSummary({
  required final double totalPrecipitationInches,

  /// Average air temperature from 10am to 8pm city time.
  required final double averageDaytimeTemperature,

  /// Average air temperature from 8pm to 10am city time.
  required final double averageOvernightTemperature,

  /// Daylight hours without rain, spent in direct sunshine.
  required final double sunnyDaylightHours,

  /// Daylight hours without rain and without direct sunshine.
  required final double cloudyDaylightHours,

  /// Daylight hours with rain. The three daylight figures add up to all hours
  /// between sunrise and sunset.
  required final double rainyDaylightHours,

  /// How uncomfortable the fortnight is; lower is better. Each 10-minute slot
  /// scores 1 point per degree its feels-like temperature is outside the
  /// [ComfortPeriod] zone for that time of day, and the slots are added up.
  required final double discomfortScore,
}) {
  static const _fortnightHalf = Duration(days: 7);
  static const _slotMinutes = 10;

  /// Summarizes the readings within 7 days either side of [now], a time on
  /// the city's own clock.
  factory from(List<HourlyTrendReading> readings, DateTime now) {
    final fortnight = readings
        .where(
          (reading) =>
              !reading.time.isBefore(now.subtract(_fortnightHalf)) &&
              reading.time.isBefore(now.add(_fortnightHalf)),
        )
        .toList();
    final warmHours = fortnight.where((reading) => reading.isDaytime).toList();
    final overnightHours = fortnight
        .where((reading) => !warmHours.contains(reading))
        .toList();
    final daylightHours = fortnight
        .where((reading) => reading.isSunUp)
        .toList();
    final dryDaylightHours = daylightHours
        .where((reading) => !reading.isRaining)
        .toList();
    final double sunnyHours = dryDaylightHours.sumBy(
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
      cloudyDaylightHours: dryDaylightHours.length - sunnyHours,
      rainyDaylightHours: (daylightHours.length - dryDaylightHours.length)
          .toDouble(),
      discomfortScore: _discomfortScore(
        readings,
        now.subtract(_fortnightHalf),
        now.add(_fortnightHalf),
      ),
    );
  }

  /// Slots are the 10 minutes from each whole step between consecutive
  /// [readings] that start in [windowStart] up to [windowEnd]. A slot's
  /// temperature is the straight line between its two readings, taken at the
  /// slot's midpoint, which is that line's average over the slot.
  static double _discomfortScore(
    List<HourlyTrendReading> readings,
    DateTime windowStart,
    DateTime windowEnd,
  ) {
    var score = 0.0;
    for (var index = 0; index + 1 < readings.length; index++) {
      final HourlyTrendReading before = readings[index];
      final HourlyTrendReading after = readings[index + 1];
      final int gapMinutes = after.time.difference(before.time).inMinutes;
      for (
        var slotMinute = 0;
        slotMinute < gapMinutes;
        slotMinute += _slotMinutes
      ) {
        final DateTime slotStart = before.time.add(
          Duration(minutes: slotMinute),
        );
        if (slotStart.isBefore(windowStart) || !slotStart.isBefore(windowEnd)) {
          continue;
        }
        final double fractionToAfter =
            (slotMinute + _slotMinutes / 2) / gapMinutes;
        final double slotTemperature =
            before.feelsLikeTemperature +
            (after.feelsLikeTemperature - before.feelsLikeTemperature) *
                fractionToAfter;
        score += ComfortPeriod.atHour(slotStart.hour)
            .degreesOutside(slotTemperature);
      }
    }
    return score;
  }
}
