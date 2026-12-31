import 'package:clock/clock.dart';
import 'package:ethan_sync/ethan_sync.dart';
import 'package:ethan_utils/ethan_utils.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../model/city.dart';
import '../model/city_forecast.dart';
import '../model/discomfort_score.dart';
import '../model/history_range.dart';
import '../model/saved_cities.dart';
import '../services/city_history_cache.dart';
import '../services/open_meteo_client.dart';
import '../services/past_year_score_cache.dart';
import '../services/saved_cities_dao.dart';

final openMeteoClientProvider = Provider<OpenMeteoClient>(
  (ref) => OpenMeteoClient(),
);

final savedCitiesDaoProvider = FutureProvider<SavedCitiesDao>((ref) async {
  final powerSync = await ref.watch(powerSyncDatabaseProvider.future);
  return SavedCitiesDao(powerSync);
});

final savedCitiesProvider =
    StreamNotifierProvider<SavedCitiesNotifier, SavedCities>(
      SavedCitiesNotifier.new,
    );

class SavedCitiesNotifier() extends StreamNotifier<SavedCities> {
  @override
  Stream<SavedCities> build() async* {
    final savedCitiesDao = await ref.watch(savedCitiesDaoProvider.future);
    yield* savedCitiesDao.watch();
  }

  /// Adds [city] to the portfolio; the first city added becomes current.
  /// Adding a city already saved changes nothing.
  Future<void> addCity(City city) async =>
      (await ref.read(savedCitiesDaoProvider.future)).addCity(city);

  /// Removes [city]; if it was current, the first remaining city becomes current.
  Future<void> removeCity(City city) async =>
      (await ref.read(savedCitiesDaoProvider.future)).removeCity(city);

  Future<void> setHiddenFromChart(City city, {required bool isHidden}) async =>
      (await ref.read(savedCitiesDaoProvider.future))
          .setHiddenFromChart(city, isHidden: isHidden);

  Future<void> makeCurrent(City city) async =>
      (await ref.read(savedCitiesDaoProvider.future)).makeCurrent(city);
}

/// The start of today on the device's clock. Everything that counts back from
/// today (history windows, the past-year score) reads this, so a test can pin
/// the day instead of drifting with the real date.
final todayProvider = Provider<DateTime>((ref) => clock.now().startOfDay);

final cityForecastProvider = FutureProvider.autoDispose
    .family<CityForecast, City>(
      (ref, city) => ref.recordWeatherUpdate(
        ref.watch(openMeteoClientProvider).fetchForecast(city),
      ),
    );

final cityHistoryCacheProvider = FutureProvider<CityHistoryCache>(
  (ref) async => CityHistoryCache(await getApplicationCacheDirectory()),
);

/// Daily highs and lows for [city] over the longest [HistoryRange], ending 3
/// days ago because the archive lags real time.
final cityHistoryProvider = FutureProvider.autoDispose
    .family<List<HistoricalDay>, City>((ref, city) async {
      final DateTime lastDay = ref.watch(todayProvider).shiftedByDays(-3);
      final OpenMeteoClient openMeteoClient = ref.watch(
        openMeteoClientProvider,
      );
      final CityHistoryCache historyCache = await ref.watch(
        cityHistoryCacheProvider.future,
      );
      return historyCache.historyOf(
        city,
        firstDay: HistoryRange.values.last.firstDayThrough(lastDay),
        lastDay: lastDay,
        fetchFrom: (from) => openMeteoClient.fetchHistory(
          city,
          firstDay: from,
          lastDay: lastDay,
        ),
      );
    });

final citySearchProvider = FutureProvider.autoDispose
    .family<List<City>, String>(
      (ref, query) => ref.watch(openMeteoClientProvider).searchCities(query),
    );

/// Feels-like temperatures and rainfall for the past 7 days through the next 7.
final cityFeelsLikeTrendProvider = FutureProvider.autoDispose
    .family<CityTrend, City>(
      (ref, city) => ref.recordWeatherUpdate(
        ref
            .watch(openMeteoClientProvider)
            .fetchFeelsLikeTrend(city, pastDays: 7, forecastDays: 8),
      ),
    );

/// Discomfort score of the past 365 days for [city], ending 3 days ago because
/// the archive lags real time. Worked out at most once a day per city: the
/// result is kept on the device (see [PastYearScoreCache]).
final cityPastYearScoreProvider = FutureProvider.autoDispose
    .family<double, City>((ref, city) async {
      final DateTime today = ref.watch(todayProvider);
      final pastYearScoreCache = PastYearScoreCache(
        await SharedPreferences.getInstance(),
      );
      final double? cachedScore = pastYearScoreCache.scoreComputedOn(
        city,
        today,
      );
      if (cachedScore != null) return cachedScore;
      final DateTime lastDay = today.shiftedByDays(-3);
      final DateTime firstDay = lastDay.shiftedByDays(-364);
      final hourlyFeelsLike = await ref
          .watch(openMeteoClientProvider)
          .fetchArchivedFeelsLike(city, firstDay: firstDay, lastDay: lastDay);
      final double score = hourlyFeelsLike.discomfortScore(
        from: firstDay,
        until: lastDay.shiftedByDays(1),
      );
      await pastYearScoreCache.save(city, today, score);
      return score;
    });

const _logger = ELogger('WeatherUpdateTime');

extension _WeatherUpdateTime on Ref {
  Future<T> recordWeatherUpdate<T>(Future<T> request) async {
    final T weather = await request;
    try {
      final SharedPreferences preferences =
          await SharedPreferences.getInstance();
      if (!mounted) return weather;
      final bool saved = await preferences.setInt(
        'weather_last_updated_at',
        clock.now().millisecondsSinceEpoch,
      );
      if (!saved) _logger.warn('Could not save the weather update time');
    } catch (error, stack) {
      _logger.warn('Could not save the weather update time', error, stack);
    }
    return weather;
  }
}
