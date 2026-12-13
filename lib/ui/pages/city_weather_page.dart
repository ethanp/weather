import 'package:ethan_ui/ethan_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../model/city.dart';
import '../../model/city_forecast.dart';
import '../../model/saved_cities.dart';
import '../../providers/weather_providers.dart';
import '../../providers/weather_refresh.dart';
import '../current_conditions_hero.dart';
import '../current_metrics_grid.dart';
import '../daily_forecast_list.dart';
import '../hourly_forecast_strip.dart';
import '../temperature_history_chart.dart';
import '../weather_refresh_body.dart';

/// One city: current conditions, hourly and 10-day forecast, metrics, history.
class const CityWeatherPage({required final City city}) extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final WeatherRefresh refresh = ref.watch(weatherRefreshProvider);
    Future<void> refreshCity() => refresh.refresh(historyCity: city);
    final AsyncValue<CityForecast> forecastAsync = ref.watch(
      cityForecastProvider(city),
    );
    final SavedCities? savedCities = ref.watch(savedCitiesProvider).value;
    final isCurrentCity = savedCities?.currentCity == city;
    return EScaffoldShell(
      appBar: EAppHeader(
        title: city.name,
        subtitle: city.locationCaption,
        actions: [
          IconButton(
            tooltip: isCurrentCity ? 'Current city' : 'Make current city',
            onPressed: isCurrentCity || savedCities == null
                ? null
                : () =>
                      ref.read(savedCitiesProvider.notifier).makeCurrent(city),
            icon: Icon(
              isCurrentCity ? Icons.star : Icons.star_border,
              color: isCurrentCity ? EColors.warning : EColors.textMuted,
            ),
          ),
          IconButton(
            tooltip: 'Refresh',
            onPressed: refreshCity,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: forecastAsync.when(
          loading: () => WeatherRefreshBody(
            onRefresh: refreshCity,
            status: const ELoadingState(message: 'Loading forecast …'),
          ),
          error: (error, _) => WeatherRefreshBody(
            onRefresh: refreshCity,
            status: EEmptyState(
              title: 'Could not load forecast',
              message: '$error',
              icon: Icons.cloud_off,
            ),
          ),
          data: (forecast) => _forecastBody(forecast, refreshCity),
        ),
      ),
    );
  }

  Widget _forecastBody(
    CityForecast forecast,
    Future<void> Function() refreshCity,
  ) {
    return WeatherRefreshBody(
      onRefresh: refreshCity,
      children: [
        CurrentConditionsHero(current: forecast.current, today: forecast.today),
        ELayout.vSpace.lg,
        HourlyForecastStrip(hourly: forecast.hourly.take(24).toList()),
        ELayout.vSpace.lg,
        DailyForecastList(daily: forecast.daily),
        ELayout.vSpace.lg,
        CurrentMetricsGrid(current: forecast.current, today: forecast.today),
        ELayout.vSpace.lg,
        TemperatureHistoryChart(city: city),
        ELayout.vSpace.xl,
        Text(
          'Weather data by Open-Meteo.com (CC BY 4.0)',
          style: EText.caption,
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}
