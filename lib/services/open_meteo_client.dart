import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';

import '../model/city.dart';
import '../model/city_forecast.dart';
import '../model/discomfort_score.dart';

/// Open-Meteo (https://open-meteo.com): free for non-commercial use, no API
/// key. Data is CC BY 4.0, so the app credits Open-Meteo.
///
/// Every request asks for US units (°F, mph, inches) and the city's own
/// timezone. A non-200 response throws an [OpenMeteoException] carrying the
/// service's stated reason.
class OpenMeteoClient({
  final http.Client? httpClient,
  final DateTime Function() now = DateTime.now,
}) {
  static final DateFormat _apiDate = DateFormat('yyyy-MM-dd');

  late final http.Client _http = httpClient ?? http.Client();

  static const _usUnits = {
    'temperature_unit': 'fahrenheit',
    'wind_speed_unit': 'mph',
    'precipitation_unit': 'inch',
    'timezone': 'auto',
  };

  Future<List<City>> searchCities(String query) async {
    final searchJson = await _getJson(
      Uri.https('geocoding-api.open-meteo.com', '/v1/search', {
        'name': query,
        'count': '10',
        'language': 'en',
      }),
    );
    final matchesJson = searchJson['results'] as List? ?? const [];
    return [
      for (final matchJson in matchesJson)
        City.fromGeocodingJson(matchJson as Map<String, dynamic>),
    ];
  }

  Future<CityForecast> fetchForecast(City city) async {
    final forecastJson = await _getJson(
      Uri.https('api.open-meteo.com', '/v1/forecast', {
        'latitude': '${city.latitude}',
        'longitude': '${city.longitude}',
        'current':
            'temperature_2m,apparent_temperature,relative_humidity_2m,'
            'dew_point_2m,is_day,precipitation,weather_code,cloud_cover,'
            'pressure_msl,visibility,uv_index,wind_speed_10m,wind_gusts_10m,'
            'wind_direction_10m',
        'hourly':
            'temperature_2m,precipitation_probability,weather_code,is_day',
        'daily':
            'weather_code,temperature_2m_max,temperature_2m_min,sunrise,'
            'sunset,uv_index_max,precipitation_sum,'
            'precipitation_probability_max',
        'forecast_days': '10',
        ..._usUnits,
      }),
    );
    return CityForecast.fromJson(forecastJson);
  }

  /// Hourly feels-like and air temperatures, precipitation, snowfall, and
  /// sunshine from [pastDays] ago through [forecastDays] ahead. Each reading's
  /// time is on the city's own clock; the result also carries the city's UTC
  /// offset, to find what time it is there now.
  Future<CityTrend> fetchFeelsLikeTrend(
    City city, {
    required int pastDays,
    required int forecastDays,
  }) async {
    final trendJson = await _getJson(
      Uri.https('api.open-meteo.com', '/v1/forecast', {
        'latitude': '${city.latitude}',
        'longitude': '${city.longitude}',
        'hourly':
            'apparent_temperature,temperature_2m,precipitation,snowfall,'
            'sunshine_duration,is_day',
        'past_days': '$pastDays',
        'forecast_days': '$forecastDays',
        ..._usUnits,
      }),
    );
    final hourlyJson = trendJson['hourly'] as Map<String, dynamic>;
    final times = hourlyJson['time'] as List;
    final int utcOffsetSeconds = trendJson['utc_offset_seconds'] as int;
    final feelsLike = hourlyJson['apparent_temperature'] as List;
    final airTemperature = hourlyJson['temperature_2m'] as List;
    final sunshine = hourlyJson['sunshine_duration'] as List;
    final isSunUp = hourlyJson['is_day'] as List;
    final precipitation = hourlyJson['precipitation'] as List;
    final snowfall = hourlyJson['snowfall'] as List;
    final readings = [
      for (var index = 0; index < times.length; index++)
        if (feelsLike[index] != null)
          HourlyTrendReading(
            time: DateTime.parse(times[index] as String),
            feelsLikeTemperature: (feelsLike[index] as num).toDouble(),
            temperature: (airTemperature[index] as num).toDouble(),
            precipitationInches:
                (precipitation[index] as num?)?.toDouble() ?? 0,
            snowfallInches: (snowfall[index] as num?)?.toDouble() ?? 0,
            sunshineSeconds: (sunshine[index] as num?)?.toDouble() ?? 0,
            isSunUp: isSunUp[index] == 1,
          ),
    ];
    return CityTrend(
      readings: readings,
      utcOffsetSeconds: utcOffsetSeconds,
      fetchedAtUtc: now().toUtc(),
    );
  }

  /// Hourly feels-like temperatures from [firstDay] through [lastDay], on the
  /// city's own clock (ERA5 reanalysis, which lags real time by a few days).
  /// Hours the archive has not filled in yet are left out.
  Future<List<ArchivedFeelsLike>> fetchArchivedFeelsLike(
    City city, {
    required DateTime firstDay,
    required DateTime lastDay,
  }) async {
    final archiveJson = await _getJson(
      Uri.https('archive-api.open-meteo.com', '/v1/archive', {
        'latitude': '${city.latitude}',
        'longitude': '${city.longitude}',
        'start_date': _apiDate.format(firstDay),
        'end_date': _apiDate.format(lastDay),
        'hourly': 'apparent_temperature',
        ..._usUnits,
      }),
    );
    final hourlyJson = archiveJson['hourly'] as Map<String, dynamic>;
    final times = hourlyJson['time'] as List;
    final feelsLike = hourlyJson['apparent_temperature'] as List;
    return [
      for (var index = 0; index < times.length; index++)
        if (feelsLike[index] != null)
          ArchivedFeelsLike(
            time: DateTime.parse(times[index] as String),
            feelsLikeTemperature: (feelsLike[index] as num).toDouble(),
          ),
    ];
  }

  /// Daily highs, lows and precipitation from [firstDay] through [lastDay]
  /// (ERA5 reanalysis, which lags real time by a few days). Days the archive
  /// has not filled in yet are left out.
  Future<List<HistoricalDay>> fetchHistory(
    City city, {
    required DateTime firstDay,
    required DateTime lastDay,
  }) async {
    final historyJson = await _getJson(
      Uri.https('archive-api.open-meteo.com', '/v1/archive', {
        'latitude': '${city.latitude}',
        'longitude': '${city.longitude}',
        'start_date': _apiDate.format(firstDay),
        'end_date': _apiDate.format(lastDay),
        'daily': 'temperature_2m_max,temperature_2m_min,precipitation_sum',
        ..._usUnits,
      }),
    );
    final dailyJson = historyJson['daily'] as Map<String, dynamic>;
    final dates = dailyJson['time'] as List;
    final highs = dailyJson['temperature_2m_max'] as List;
    final lows = dailyJson['temperature_2m_min'] as List;
    final precipitation = dailyJson['precipitation_sum'] as List;
    return [
      for (var index = 0; index < dates.length; index++)
        if (highs[index] != null && lows[index] != null)
          HistoricalDay(
            date: DateTime.parse(dates[index] as String),
            high: (highs[index] as num).toDouble(),
            low: (lows[index] as num).toDouble(),
            precipitationInches:
                (precipitation[index] as num?)?.toDouble() ?? 0,
          ),
    ];
  }

  Future<Map<String, dynamic>> _getJson(Uri requestUri) async {
    final response = await _http
        .get(requestUri)
        .timeout(const Duration(seconds: 30));
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw OpenMeteoException(
        body['reason'] as String? ?? 'HTTP ${response.statusCode}',
      );
    }
    return body;
  }
}

class const OpenMeteoException(final String reason) implements Exception {
  @override
  String toString() => 'Open-Meteo: $reason';
}
