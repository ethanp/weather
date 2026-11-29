import 'dart:math' as math;

import 'package:ethan_ui/ethan_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../model/city.dart';
import '../../model/city_forecast.dart';
import '../../providers/weather_providers.dart';
import '../../services/saved_cities_store.dart';
import '../feels_like_portfolio_chart.dart';
import 'city_search_page.dart';
import 'city_weather_page.dart';

/// The portfolio of saved cities, best weather score (lowest) first. The
/// chart above lists the current city first, for its gold line.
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
          data: (savedCities) => _citiesBody(context, ref, savedCities),
        ),
      ),
    );
  }

  Widget _citiesBody(
    BuildContext context,
    WidgetRef ref,
    SavedCities savedCities,
  ) {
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
    final citiesBestFirst = _citiesBestScoreFirst(ref, savedCities.cities);
    return ListView(
      padding: const EdgeInsets.all(ELayout.spaceLg),
      children: [
        FeelsLikePortfolioChart(cities: [currentCity, ...otherCities]),
        const SizedBox(height: ELayout.spaceLg),
        const _RowColumnHeader(),
        for (final city in citiesBestFirst) ...[
          _CityRow(
            city: city,
            isCurrent: city == currentCity,
            scoreColor: _scoreColorOf(ref, city, citiesBestFirst),
          ),
          const SizedBox(height: ELayout.spaceSm),
        ],
        const SizedBox(height: ELayout.spaceXs),
        Text(
          'Rain is the 14-day total. Day and Night are average temperatures, '
          '10am-8pm and 8pm-10am. Sunny, Cloudy and Rainy are daylight hours '
          'over the 14 days. Score: lower is better.',
          style: EText.caption,
        ),
        const SizedBox(height: ELayout.spaceLg),
        Text(
          'Weather data by Open-Meteo.com (CC BY 4.0)',
          style: EText.caption,
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  /// Lowest discomfort score first. Cities whose trend has not loaded yet
  /// wait at the end, then move into place as their scores arrive.
  List<City> _citiesBestScoreFirst(WidgetRef ref, List<City> cities) {
    double scoreOf(City city) =>
        ref
            .watch(cityFeelsLikeTrendProvider(city))
            .value
            ?.fortnightSummary
            .discomfortScore ??
        double.infinity;
    return [...cities]
      ..sort((first, second) => scoreOf(first).compareTo(scoreOf(second)));
  }

  /// Green for the best score on the page through red for the worst, so the
  /// ranking reads without comparing numbers. Null until two cities have
  /// scores to compare.
  Color? _scoreColorOf(WidgetRef ref, City city, List<City> cities) {
    final scores = cities
        .map(
          (rankedCity) => ref
              .watch(cityFeelsLikeTrendProvider(rankedCity))
              .value
              ?.fortnightSummary
              .discomfortScore,
        )
        .nonNulls
        .toList();
    final double? score = ref
        .watch(cityFeelsLikeTrendProvider(city))
        .value
        ?.fortnightSummary
        .discomfortScore;
    if (score == null || scores.length < 2) return null;
    final double best = scores.reduce(math.min);
    final double worst = scores.reduce(math.max);
    if (worst == best) return EColors.success;
    return Color.lerp(
      EColors.success,
      EColors.danger,
      (score - best) / (worst - best),
    );
  }

  Future<void> _showCitySearchPage(BuildContext context) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => const CitySearchPage()),
    );
  }
}

enum _RowColumn({required final String label, required final int flex}) {
  feelsLike(label: 'Feels', flex: 4),
  rain(label: 'Rain', flex: 5),
  dayAverage(label: 'Day', flex: 5),
  nightAverage(label: 'Night', flex: 5),
  sunnyHours(label: 'Sunny', flex: 5),
  cloudyHours(label: 'Cloudy', flex: 5),
  rainyHours(label: 'Rainy', flex: 5),
  score(label: 'Score', flex: 6);

  /// Room for a name, then the figures. Shared by the header and every row
  /// so each figure sits under its label.
  static const nameWidth = 130.0;
  static const nameGap = ELayout.spaceSm;
  static const actionsWidth = 44.0;

  /// Width of a row's border plus its inner padding.
  static const rowInset = 1.0 + ELayout.spaceMd;
}

/// Column labels, shown once above the rows.
class const _RowColumnHeader() extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(
        left: _RowColumn.rowInset,
        right: _RowColumn.rowInset,
        bottom: ELayout.spaceXs,
      ),
      child: Row(
        children: [
          const SizedBox(width: _RowColumn.nameWidth + _RowColumn.nameGap),
          for (final column in _RowColumn.values)
            Expanded(
              flex: column.flex,
              child: Text(
                column.label,
                textAlign: TextAlign.right,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: EText.caption,
              ),
            ),
          const SizedBox(width: _RowColumn.actionsWidth),
        ],
      ),
    );
  }
}

class const _CityRow({
  required final City city,
  required final bool isCurrent,
  required final Color? scoreColor,
}) extends ConsumerWidget {
  static final NumberFormat _scoreFormat = NumberFormat.decimalPattern();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<CityTrend> trendAsync = ref.watch(
      cityFeelsLikeTrendProvider(city),
    );
    return EListRow(
      onActivated: () => Navigator.of(context).push<void>(
        MaterialPageRoute<void>(builder: (_) => CityWeatherPage(city: city)),
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: ELayout.spaceMd,
        vertical: ELayout.spaceMd,
      ),
      gap: _RowColumn.nameGap,
      leadingWidth: _RowColumn.nameWidth,
      leading: _cityName(),
      trailing: Row(
        children: [
          if (trendAsync.hasValue)
            for (final column in _RowColumn.values)
              Expanded(
                flex: column.flex,
                child: _figure(column, trendAsync.requireValue),
              )
          else
            const Spacer(),
          SizedBox(
            width: _RowColumn.actionsWidth,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                IconButton(
                  tooltip: 'Remove ${city.name}',
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 26,
                    minHeight: 26,
                  ),
                  onPressed: () =>
                      ref.read(savedCitiesProvider.notifier).removeCity(city),
                  icon: const Icon(
                    Icons.delete_outline,
                    size: 15,
                    color: EColors.textMuted,
                  ),
                ),
                const Icon(
                  Icons.chevron_right,
                  size: 14,
                  color: EColors.textMuted,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _cityName() {
    return Row(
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
          const SizedBox(width: ELayout.spaceXs),
          const Icon(Icons.star, size: 12, color: EColors.warning),
        ],
      ],
    );
  }

  Widget _figure(_RowColumn column, CityTrend trend) {
    final FortnightSummary fortnight = trend.fortnightSummary;
    final String figure = switch (column) {
      _RowColumn.feelsLike =>
        '${trend.readingNow.feelsLikeTemperature.round()}°',
      _RowColumn.rain =>
        '${fortnight.totalPrecipitationInches.toStringAsFixed(1)} in',
      _RowColumn.dayAverage =>
        '${fortnight.averageDaytimeTemperature.round()}°',
      _RowColumn.nightAverage =>
        '${fortnight.averageOvernightTemperature.round()}°',
      _RowColumn.sunnyHours => '${fortnight.sunnyDaylightHours.round()}',
      _RowColumn.cloudyHours => '${fortnight.cloudyDaylightHours.round()}',
      _RowColumn.rainyHours => '${fortnight.rainyDaylightHours.round()}',
      _RowColumn.score => _scoreFormat.format(
        fortnight.discomfortScore.round(),
      ),
    };
    final TextStyle style = column == _RowColumn.score
        ? EText.label.medium.bold.copyWith(color: scoreColor)
        : EText.label.medium;
    return Text(figure, textAlign: TextAlign.right, maxLines: 1, style: style);
  }
}
