import 'package:ethan_ui/ethan_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../model/city.dart';
import '../../model/city_forecast.dart';
import '../../providers/weather_providers.dart';
import '../../services/saved_cities_store.dart';
import '../current_conditions_hero.dart';
import '../current_metrics_grid.dart';
import '../daily_forecast_list.dart';
import '../hourly_forecast_strip.dart';
import '../temperature_history_chart.dart';

/// One city: current conditions, hourly and 10-day forecast, metrics, history.
class const CityWeatherPage({required final City city}) extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
            onPressed: () {
              ref.invalidate(cityForecastProvider(city));
              ref.invalidate(cityHistoryProvider(city));
            },
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: forecastAsync.when(
          loading: () => const ELoadingState(message: 'Loading forecast …'),
          error: (error, _) => EEmptyState(
            title: 'Could not load forecast',
            message: '$error',
            icon: Icons.cloud_off,
          ),
          data: (forecast) => _forecastBody(forecast),
        ),
      ),
    );
  }

  Widget _forecastBody(CityForecast forecast) {
    return ListView(
      padding: const EdgeInsets.all(ELayout.spaceLg),
      children: [
        CurrentConditionsHero(current: forecast.current, today: forecast.today),
        const SizedBox(height: ELayout.spaceLg),
        HourlyForecastStrip(hourly: forecast.hourly.take(24).toList()),
        const SizedBox(height: ELayout.spaceLg),
        DailyForecastList(daily: forecast.daily),
        const SizedBox(height: ELayout.spaceLg),
        CurrentMetricsGrid(current: forecast.current, today: forecast.today),
        const SizedBox(height: ELayout.spaceLg),
        TemperatureHistoryChart(city: city),
        const SizedBox(height: ELayout.spaceXl),
        Text(
          'Weather data by Open-Meteo.com (CC BY 4.0)',
          style: EText.caption,
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}
