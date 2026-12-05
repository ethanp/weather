import 'dart:math' as math;

import 'package:ethan_ui/ethan_ui.dart';
import 'package:ethan_utils/ethan_utils.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../model/city.dart';
import '../../model/city_forecast.dart';
import '../../model/comfort_period.dart';
import '../../providers/weather_providers.dart';
import '../../services/saved_cities_store.dart';
import '../feels_like_portfolio_chart.dart';
import '../comfort_period_color.dart';
import 'city_search_page.dart';
import 'city_weather_page.dart';

/// The portfolio of saved cities, best weather score (lowest) first. The
/// chart above lists the current city first, for its gold line.
class const CitiesPage() extends ConsumerStatefulWidget {
  @override
  ConsumerState<CitiesPage> createState() => _CitiesPageState();
}

class _CitiesPageState() extends ConsumerState<CitiesPage> {
  /// The city whose row the pointer is over; the chart highlights its line.
  City? _hoveredCity;

  @override
  Widget build(BuildContext context) {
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
        FeelsLikePortfolioChart(
          cities: [currentCity, ...otherCities],
          highlightedCity: _hoveredCity,
        ),
        ELayout.vSpace.lg,
        _cityTable(citiesBestFirst, currentCity),
        ELayout.vSpace.xs,
        Text(
          'Rain is the 14-day total. Day and Night are average temperatures, '
          '10am-8pm and 8pm-10am. Sunny, Cloudy and Rainy are daylight hours '
          'over the 14 days. Under Score, 14d is each city\'s discomfort over those 14 '
          'days and 1y is the same over the past year. Scores are in thousands of '
          'points, rounded down; lower is better.',
          style: EText.caption,
        ),
        ELayout.vSpace.lg,
        Text(
          'Weather data by Open-Meteo.com (CC BY 4.0)',
          style: EText.caption,
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  /// Header and one row per city. Narrower than [_RowColumn.minTableWidth]
  /// (a phone) the table keeps that width and scrolls sideways instead of
  /// squeezing every figure into a few pixels.
  Widget _cityTable(List<City> citiesBestFirst, City currentCity) {
    final Widget table = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _RowColumnHeader(),
        for (final city in citiesBestFirst) ...[
          _CityRow(
            city: city,
            isCurrent: city == currentCity,
            onHoverChanged: (isHovered) => setState(
              () => _hoveredCity = isHovered
                  ? city
                  : (_hoveredCity == city ? null : _hoveredCity),
            ),
            fortnightScoreColor: _scoreColorOf(
              _fortnightScoreOf(ref, city),
              citiesBestFirst.map(
                (rankedCity) => _fortnightScoreOf(ref, rankedCity),
              ),
            ),
            yearScoreColor: _scoreColorOf(
              _yearScoreOf(ref, city),
              citiesBestFirst.map(
                (rankedCity) => _yearScoreOf(ref, rankedCity),
              ),
            ),
          ),
          ELayout.vSpace.sm,
        ],
      ],
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= _RowColumn.minTableWidth) return table;
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(width: _RowColumn.minTableWidth, child: table),
        );
      },
    );
  }

  /// Lowest 14-day discomfort score first. Cities whose trend has not loaded
  /// yet wait at the end, then move into place as their scores arrive.
  List<City> _citiesBestScoreFirst(WidgetRef ref, List<City> cities) {
    double scoreOf(City city) =>
        _fortnightScoreOf(ref, city) ?? double.infinity;
    return [...cities]
      ..sort((first, second) => scoreOf(first).compareTo(scoreOf(second)));
  }

  double? _fortnightScoreOf(WidgetRef ref, City city) => ref
      .watch(cityFeelsLikeTrendProvider(city))
      .value
      ?.fortnightSummary
      .discomfortScore;

  double? _yearScoreOf(WidgetRef ref, City city) =>
      ref.watch(cityPastYearScoreProvider(city)).value;

  /// Green for the best score among [allScores] through red for the worst, so
  /// the ranking reads without comparing numbers. Null until two scores are
  /// there to compare.
  Color? _scoreColorOf(double? score, Iterable<double?> allScores) {
    final loadedScores = allScores.nonNulls.toList();
    if (score == null || loadedScores.length < 2) return null;
    final double best = loadedScores.reduce(math.min);
    final double worst = loadedScores.reduce(math.max);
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

/// Columns that belong together, titled once in the header.
enum _ColumnGroup({required final String label}) {
  conditions(label: 'Conditions'),
  averageTemperature(label: 'Avg temp'),
  daylightHours(label: 'Daylight hrs'),
  score(label: 'Score');

  List<_RowColumn> get columns =>
      _RowColumn.values.where((column) => column.group == this).toList();

  int get flex => columns.sumBy((column) => column.flex.toDouble()).round();
}

enum _RowColumn({
  required final String label,
  required final int flex,
  required final _ColumnGroup group,
}) {
  feelsLike(label: 'Feels', flex: 5, group: _ColumnGroup.conditions),
  rain(label: 'Rain', flex: 5, group: _ColumnGroup.conditions),
  dayAverage(label: 'Day', flex: 5, group: _ColumnGroup.averageTemperature),
  nightAverage(label: 'Night', flex: 5, group: _ColumnGroup.averageTemperature),
  sunnyHours(label: 'Sunny', flex: 5, group: _ColumnGroup.daylightHours),
  cloudyHours(label: 'Cloudy', flex: 5, group: _ColumnGroup.daylightHours),
  rainyHours(label: 'Rainy', flex: 5, group: _ColumnGroup.daylightHours),
  fortnightScore(label: '14d', flex: 5, group: _ColumnGroup.score),
  yearScore(label: '1y', flex: 5, group: _ColumnGroup.score);

  /// Room for a name, then the figures. Shared by the header and every row
  /// so each figure sits under its label.
  static const nameWidth = 110.0;
  static const nameGap = ELayout.spaceSm;
  static const actionsWidth = 44.0;

  /// Narrowest width at which the figures stay readable; a narrower screen
  /// scrolls the table sideways.
  static const minTableWidth = 840.0;

  /// Width of a row's border plus its inner padding.
  static const rowInset = 1.0 + ELayout.spaceMd;

  static const _groupGap = ELayout.spaceLg;

  /// The columns laid out in their groups, a gap between groups. The header
  /// and every row build through this, so each figure sits under its label.
  /// [headingFor], when given, puts a title over each group.
  static Widget groupedColumns({
    required Widget Function(_RowColumn column) cellFor,
    Widget Function(_ColumnGroup group)? headingFor,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (final group in _ColumnGroup.values)
          Expanded(
            flex: group.flex,
            child: Padding(
              padding: EdgeInsets.only(
                left: group == _ColumnGroup.values.first ? 0 : _groupGap,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (headingFor != null) headingFor(group),
                  Row(
                    children: [
                      for (final column in group.columns)
                        Expanded(flex: column.flex, child: cellFor(column)),
                    ],
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Group titles and column labels, shown once above the rows.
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
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          const SizedBox(width: _RowColumn.nameWidth + _RowColumn.nameGap),
          Expanded(
            child: _RowColumn.groupedColumns(
              headingFor: _groupTitle,
              cellFor: (column) => Text(
                column.label,
                textAlign: TextAlign.right,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: EText.caption,
              ),
            ),
          ),
          const SizedBox(width: _RowColumn.actionsWidth),
        ],
      ),
    );
  }

  Widget _groupTitle(_ColumnGroup group) {
    return Container(
      margin: const EdgeInsets.only(bottom: ELayout.spaceXs),
      padding: const EdgeInsets.only(bottom: 2),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: EColors.border)),
      ),
      child: Text(
        group.label,
        textAlign: TextAlign.center,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: EText.caption.copyWith(color: EColors.textSecondary),
      ),
    );
  }
}

class const _CityRow({
  required final City city,
  required final bool isCurrent,
  required final ValueChanged<bool> onHoverChanged,
  required final Color? fortnightScoreColor,
  required final Color? yearScoreColor,
}) extends ConsumerWidget {
  static const _currentRowWhiteAlpha = 0.1;
  static const _currentRowBorderAlpha = 0.4;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<CityTrend> trendAsync = ref.watch(
      cityFeelsLikeTrendProvider(city),
    );
    final AsyncValue<double> yearScoreAsync = ref.watch(
      cityPastYearScoreProvider(city),
    );
    final row = EListRow(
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
          Expanded(
            child: _RowColumn.groupedColumns(
              cellFor: (column) => _cell(column, trendAsync, yearScoreAsync),
            ),
          ),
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
    return MouseRegion(
      onEnter: (_) => onHoverChanged(true),
      onExit: (_) => onHoverChanged(false),
      child: isCurrent ? _tintedWhite(row) : row,
    );
  }

  /// The current city's row washed white, so it stands apart from the rest
  /// the way its star and gold line do.
  Widget _tintedWhite(Widget row) {
    return DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: _currentRowWhiteAlpha),
        borderRadius: ELayout.borderRadiusXl,
        border: Border.all(
          color: Colors.white.withValues(alpha: _currentRowBorderAlpha),
        ),
      ),
      child: row,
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
          ELayout.hSpace.xs,
          const Icon(Icons.star, size: 12, color: EColors.warning),
        ],
      ],
    );
  }

  /// A column's figure, or nothing while the data behind it is still loading.
  Widget _cell(
    _RowColumn column,
    AsyncValue<CityTrend> trendAsync,
    AsyncValue<double> yearScoreAsync,
  ) {
    if (column == _RowColumn.yearScore) {
      return yearScoreAsync.hasValue
          ? _scoreFigure(yearScoreAsync.requireValue, yearScoreColor)
          : const SizedBox.shrink();
    }
    return trendAsync.hasValue
        ? _figure(column, trendAsync.requireValue)
        : const SizedBox.shrink();
  }

  Widget _scoreFigure(double score, Color? color) => Text(
    '${(score / 1000).truncate()}',
    textAlign: TextAlign.right,
    maxLines: 1,
    style: EText.label.medium.bold.copyWith(color: color),
  );

  Widget _figure(_RowColumn column, CityTrend trend) {
    final FortnightSummary fortnight = trend.fortnightSummary;
    if (column == _RowColumn.fortnightScore) {
      return _scoreFigure(fortnight.discomfortScore, fortnightScoreColor);
    }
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
      _RowColumn.fortnightScore || _RowColumn.yearScore => '',
    };
    return Text(
      figure,
      textAlign: TextAlign.right,
      maxLines: 1,
      style: EText.label.medium.copyWith(
        color: _temperatureColor(column, trend, fortnight),
      ),
    );
  }

  /// A temperature column's figure, colored as the chart colors that
  /// temperature; null for other columns. Feels-like follows whether it is
  /// daytime in the city right now.
  Color? _temperatureColor(
    _RowColumn column,
    CityTrend trend,
    FortnightSummary fortnight,
  ) => switch (column) {
    _RowColumn.feelsLike => ComfortPeriod.atHour(
      trend.readingNow.time.hour,
    ).colorOf(trend.readingNow.feelsLikeTemperature),
    _RowColumn.dayAverage => ComfortPeriod.daytime.colorOf(
      fortnight.averageDaytimeTemperature,
    ),
    _RowColumn.nightAverage => ComfortPeriod.overnight.colorOf(
      fortnight.averageOvernightTemperature,
    ),
    _ => null,
  };
}
