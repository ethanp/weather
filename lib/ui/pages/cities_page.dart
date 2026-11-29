import 'package:ethan_ui/ethan_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../model/city.dart';
import '../../model/city_forecast.dart';
import '../../providers/weather_providers.dart';
import '../../services/saved_cities_store.dart';
import '../feels_like_portfolio_chart.dart';
import 'city_search_page.dart';
import 'city_weather_page.dart';

/// The portfolio of saved cities, current city first.
class const CitiesPage() extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<SavedCities> savedCitiesAsync = ref.watch(
      savedCitiesProvider,
    );
    return EScaffoldShell(
      appBar: EAppHeader(
        title: 'Weather',
        subtitle: 'Cities',
        actions: [
          IconButton(
            tooltip: 'Add city',
            onPressed: () => _showCitySearchPage(context),
            icon: const Icon(Icons.add),
          ),
        ],
      ),
      body: SafeArea(
        child: savedCitiesAsync.when(
          loading: () => const ELoadingState(message: 'Loading cities …'),
          error: (error, _) => EEmptyState(
            title: 'Could not load cities',
            message: '$error',
            icon: Icons.error_outline,
          ),
          data: (savedCities) => _citiesBody(context, savedCities),
        ),
      ),
    );
  }

  Widget _citiesBody(BuildContext context, SavedCities savedCities) {
    if (savedCities.cities.isEmpty) {
      return EEmptyState(
        title: 'No cities yet',
        message: 'Add a city to see its forecast, history, and conditions.',
        icon: Icons.wb_sunny_outlined,
        action: FilledButton.icon(
          onPressed: () => _showCitySearchPage(context),
          icon: const Icon(Icons.add, size: 16),
          label: const Text('Add city'),
        ),
      );
    }
    final currentCity = savedCities.currentCity!;
    final otherCities = savedCities.cities
        .where((city) => city != currentCity)
        .toList();
    return ListView(
      padding: const EdgeInsets.all(ELayout.spaceLg),
      children: [
        FeelsLikePortfolioChart(cities: savedCities.cities),
        const SizedBox(height: ELayout.spaceLg),
        for (final city in [currentCity, ...otherCities]) ...[
          _CityRow(city: city, isCurrent: city == currentCity),
          const SizedBox(height: ELayout.spaceSm),
        ],
        const SizedBox(height: ELayout.spaceLg),
        Text(
          'Weather data by Open-Meteo.com (CC BY 4.0)',
          style: EText.caption,
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  Future<void> _showCitySearchPage(BuildContext context) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => const CitySearchPage()),
    );
  }
}

class const _CityRow({required final City city, required final bool isCurrent})
    extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<CityForecast> forecastAsync = ref.watch(
      cityForecastProvider(city),
    );
    final AsyncValue<List<HourlyTrendReading>> trendAsync = ref.watch(
      cityFeelsLikeTrendProvider(city),
    );
    return EListRow(
      onActivated: () => Navigator.of(context).push<void>(
        MaterialPageRoute<void>(builder: (_) => CityWeatherPage(city: city)),
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: ELayout.spaceMd,
        vertical: ELayout.spaceSm,
      ),
      gap: ELayout.spaceSm,
      leading: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Flexible(
                child: Text(
                  city.name,
                  style: EText.label.medium.semibold,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (isCurrent) ...[
                const SizedBox(width: ELayout.spaceSm),
                const EStatusChip(label: 'Current', tone: EStatusTone.accent),
              ],
            ],
          ),
          const SizedBox(height: 2),
          Text(
            forecastAsync.hasValue
                ? forecastAsync.requireValue.current.condition.label
                : city.locationCaption,
            style: EText.caption,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          if (forecastAsync.hasValue && trendAsync.hasValue)
            _stats(
              forecastAsync.requireValue.current,
              FortnightSummary.from(trendAsync.requireValue, DateTime.now()),
            ),
        ],
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (forecastAsync.hasValue) _temperatures(forecastAsync.requireValue),
          IconButton(
            tooltip: 'Remove ${city.name}',
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
            onPressed: () =>
                ref.read(savedCitiesProvider.notifier).removeCity(city),
            icon: const Icon(
              Icons.delete_outline,
              size: 15,
              color: EColors.textMuted,
            ),
          ),
          const Icon(Icons.chevron_right, size: 14, color: EColors.textMuted),
        ],
      ),
    );
  }

  /// Current feels-like plus the past-7-to-next-7-days totals and averages.
  Widget _stats(CurrentConditions current, FortnightSummary fortnight) {
    return Padding(
      padding: const EdgeInsets.only(top: ELayout.spaceSm),
      child: Wrap(
        spacing: ELayout.spaceLg,
        runSpacing: ELayout.spaceXs,
        children: [
          _RowStat(
            label: 'Feels like',
            value: '${current.apparentTemperature.round()}°',
          ),
          _RowStat(
            label: '14-day rain',
            value:
                '${fortnight.totalPrecipitationInches.toStringAsFixed(1)} in',
          ),
          _RowStat(
            label: '10a-8p avg',
            value: '${fortnight.averageDaytimeTemperature.round()}°',
          ),
          _RowStat(
            label: '8p-10a avg',
            value: '${fortnight.averageOvernightTemperature.round()}°',
          ),
          _RowStat(
            label: 'Sunny / cloudy hrs',
            value:
                '${fortnight.sunnyDaylightHours.round()} / '
                '${fortnight.cloudyDaylightHours.round()}',
          ),
        ],
      ),
    );
  }

  Widget _temperatures(CityForecast forecast) {
    return Padding(
      padding: const EdgeInsets.only(right: ELayout.spaceSm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '${forecast.current.temperature.round()}°',
            style: EText.headline.small,
          ),
          Text(
            'H:${forecast.today.high.round()}° L:${forecast.today.low.round()}°',
            style: EText.caption,
          ),
        ],
      ),
    );
  }
}

class const _RowStat({required final String label, required final String value})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: EText.caption),
        Text(value, style: EText.label.medium.semibold),
      ],
    );
  }
}
