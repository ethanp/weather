import 'package:ethan_utils/ethan_utils.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../model/city.dart';
import '../model/city_forecast.dart';
import '../model/discomfort_score.dart';
import '../services/open_meteo_client.dart';
import '../services/past_year_score_cache.dart';
import '../services/saved_cities_store.dart';

final openMeteoClientProvider = Provider<OpenMeteoClient>(
  (ref) => OpenMeteoClient(),
);

final savedCitiesProvider =
    AsyncNotifierProvider<SavedCitiesNotifier, SavedCities>(
      SavedCitiesNotifier.new,
    );

class SavedCitiesNotifier() extends AsyncNotifier<SavedCities> {
  late final SavedCitiesStore _savedCitiesStore;

  @override
  Future<SavedCities> build() async {
    _savedCitiesStore = SavedCitiesStore(await SharedPreferences.getInstance());
    return _savedCitiesStore.load();
  }

  /// Adds [city] to the portfolio; the first city added becomes current.
  /// Adding a city already saved changes nothing.
  Future<void> addCity(City city) async {
    final savedCities = state.requireValue;
    if (savedCities.cities.contains(city)) return;
    await _replaceWith(
      SavedCities(
        cities: [...savedCities.cities, city],
        currentCityId: savedCities.currentCityId ?? city.id,
      ),
    );
  }

  /// Removes [city]; if it was current, the first remaining city becomes current.
  Future<void> removeCity(City city) async {
    final savedCities = state.requireValue;
    final remainingCities = savedCities.cities
        .where((savedCity) => savedCity != city)
        .toList();
    await _replaceWith(
      SavedCities(
        cities: remainingCities,
        currentCityId: savedCities.currentCityId == city.id
            ? remainingCities.firstOrNull?.id
            : savedCities.currentCityId,
      ),
    );
  }

  Future<void> makeCurrent(City city) async {
    await _replaceWith(
      SavedCities(cities: state.requireValue.cities, currentCityId: city.id),
    );
  }

  Future<void> _replaceWith(SavedCities savedCities) async {
    await _savedCitiesStore.save(savedCities);
    state = AsyncData(savedCities);
  }
}

final cityForecastProvider = FutureProvider.autoDispose
    .family<CityForecast, City>(
      (ref, city) => ref.watch(openMeteoClientProvider).fetchForecast(city),
    );

/// Past 5 years of daily highs and lows for [city], ending 3 days ago because
/// the archive lags real time.
final cityHistoryProvider = FutureProvider.autoDispose
    .family<List<HistoricalDay>, City>((ref, city) {
      final lastDay = DateTime.now().startOfDay.shiftedByDays(-3);
      return ref
          .watch(openMeteoClientProvider)
          .fetchHistory(
            city,
            firstDay: lastDay.shiftedByDays(-5 * 365),
            lastDay: lastDay,
          );
    });

final citySearchProvider = FutureProvider.autoDispose
    .family<List<City>, String>(
      (ref, query) => ref.watch(openMeteoClientProvider).searchCities(query),
    );

/// Feels-like temperatures and rainfall for the past 7 days through the next 7.
final cityFeelsLikeTrendProvider = FutureProvider.autoDispose
    .family<CityTrend, City>(
      (ref, city) => ref
          .watch(openMeteoClientProvider)
          .fetchFeelsLikeTrend(city, pastDays: 7, forecastDays: 8),
    );

/// Discomfort score of the past 365 days for [city], ending 3 days ago because
/// the archive lags real time. Worked out at most once a day per city: the
/// result is kept on the device (see [PastYearScoreCache]).
final cityPastYearScoreProvider = FutureProvider.autoDispose
    .family<double, City>((ref, city) async {
      final DateTime today = DateTime.now().startOfDay;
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
