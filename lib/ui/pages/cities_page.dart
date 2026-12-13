import 'dart:math' as math;

import 'package:ethan_ui/ethan_ui.dart';
import 'package:ethan_utils/ethan_utils.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../model/city.dart';
import '../../model/city_forecast.dart';
import '../../model/comfort_period.dart';
import '../../model/saved_cities.dart';
import '../../providers/weather_providers.dart';
import '../../providers/weather_refresh.dart';
import '../chart_visibility_toggle.dart';
import '../comfort_period_color.dart';
import '../feels_like_portfolio_chart.dart';
import '../weather_refresh_body.dart';
import 'city_search_page.dart';
import 'city_weather_page.dart';

/// The portfolio of saved cities, ordered by whichever column header the user
/// last tapped: best 14-day weather score (lowest) first until then. The chart
/// above lists the current city first, for its gold line.
class const CitiesPage() extends ConsumerStatefulWidget {
  @override
  ConsumerState<CitiesPage> createState() => _CitiesPageState();
}

class _CitiesPageState() extends ConsumerState<CitiesPage> {
  /// The city whose row the pointer is over; the chart highlights its line.
  City? _hoveredCity;

  /// The column the rows are ordered by, and whether highest comes first.
  _RowColumn _sortColumn = _RowColumn.fortnightScore;
  bool _isSortDescending = _RowColumn.fortnightScore.startsSortedDescending;

  /// How far the table is scrolled sideways, which the city names and the
  /// figure columns follow to keep the names in place.
  final ScrollController _tableScrollController = ScrollController();

  @override
  void dispose() {
    _tableScrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final WeatherRefresh refresh = ref.watch(weatherRefreshProvider);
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
          loading: () => WeatherRefreshBody(
            onRefresh: refresh.refresh,
            status: const ELoadingState(message: 'Loading cities …'),
          ),
          error: (error, _) => WeatherRefreshBody(
            onRefresh: () async {
              ref.invalidate(savedCitiesProvider);
            },
            status: EEmptyState(
              title: 'Could not load cities',
              message: '$error',
              icon: Icons.error_outline,
            ),
          ),
          data: (savedCities) =>
              _citiesBody(context, ref, savedCities, refresh),
        ),
      ),
    );
  }

  Widget _citiesBody(
    BuildContext context,
    WidgetRef ref,
    SavedCities savedCities,
    WeatherRefresh refresh,
  ) {
    if (savedCities.cities.isEmpty) {
      return WeatherRefreshBody(
        onRefresh: refresh.refresh,
        status: EEmptyState(
          title: 'No cities yet',
          message: 'Add a city to see its forecast, history, and conditions.',
          icon: Icons.wb_sunny_outlined,
          action: FilledButton.icon(
            onPressed: () => _showCitySearchPage(context),
            icon: const Icon(Icons.add, size: 16),
            label: const Text('Add city'),
          ),
        ),
      );
    }
    final currentCity = savedCities.currentCity!;
    final otherCities = savedCities.cities
        .where((city) => city != currentCity)
        .toList();
    final chartCities = [currentCity, ...otherCities];
    final citiesInSortOrder = _citiesInSortOrder(ref, savedCities.cities);
    return WeatherRefreshBody(
      onRefresh: refresh.refresh,
      children: [
        FeelsLikePortfolioChart(
          cities: chartCities,
          hiddenCities: savedCities.citiesHiddenFromChart,
          highlightedCity: _hoveredCity,
        ),
        ELayout.vSpace.lg,
        _cityTable(
          citiesInSortOrder,
          currentCity,
          chartCities: chartCities,
          citiesHiddenFromChart: savedCities.citiesHiddenFromChart,
        ),
      ],
    );
  }

  /// Header and one row per city. Narrower than [_TableLayout.minTableWidth]
  /// (a phone) the table keeps that width and scrolls sideways instead of
  /// squeezing every figure into a few pixels.
  Widget _cityTable(
    List<City> citiesInSortOrder,
    City currentCity, {
    required List<City> chartCities,
    required Set<City> citiesHiddenFromChart,
  }) {
    final tableLayout = _TableLayout.of(context, citiesInSortOrder);
    final Widget table = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _RowColumnHeader(
          tableLayout: tableLayout,
          tableScrollController: _tableScrollController,
          sortColumn: _sortColumn,
          isSortDescending: _isSortDescending,
          onColumnSelected: _sortBy,
        ),
        for (final city in citiesInSortOrder) ...[
          _CityRow(
            tableLayout: tableLayout,
            tableScrollController: _tableScrollController,
            city: city,
            isCurrent: city == currentCity,
            isOnChart: !citiesHiddenFromChart.contains(city),
            chartLineColor: FeelsLikePortfolioChart.lineColorOfCityAt(
              chartCities.indexOf(city),
            ),
            onHoverChanged: (isHovered) => setState(
              () => _hoveredCity = isHovered
                  ? city
                  : (_hoveredCity == city ? null : _hoveredCity),
            ),
            fortnightScoreColor: _scoreColorOf(
              _figureOf(ref, city, _RowColumn.fortnightScore),
              citiesInSortOrder.map(
                (rankedCity) =>
                    _figureOf(ref, rankedCity, _RowColumn.fortnightScore),
              ),
            ),
            yearScoreColor: _scoreColorOf(
              _figureOf(ref, city, _RowColumn.yearScore),
              citiesInSortOrder.map(
                (rankedCity) =>
                    _figureOf(ref, rankedCity, _RowColumn.yearScore),
              ),
            ),
          ),
          SizedBox(height: _RowColumn.rowGap),
        ],
      ],
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= tableLayout.minTableWidth) return table;
        return SingleChildScrollView(
          controller: _tableScrollController,
          physics: const ClampingScrollPhysics(),
          scrollDirection: Axis.horizontal,
          child: SizedBox(width: tableLayout.minTableWidth, child: table),
        );
      },
    );
  }

  /// Tapping the column the rows are ordered by reverses them; tapping another
  /// puts that column's best end first (lowest score, highest temperature).
  void _sortBy(_RowColumn column) => setState(() {
    if (column == _sortColumn) {
      _isSortDescending = !_isSortDescending;
      return;
    }
    _sortColumn = column;
    _isSortDescending = column.startsSortedDescending;
  });

  /// Ordered by the sort column. Cities whose figure has not loaded yet wait at
  /// the end either way, then move into place as it arrives. Equal figures
  /// keep alphabetical order, so the order never depends on load order.
  List<City> _citiesInSortOrder(WidgetRef ref, List<City> cities) {
    final Map<City, double?> sortFigures = {
      for (final city in cities) city: _figureOf(ref, city, _sortColumn),
    };
    return [...cities]..sort((first, second) {
      final double? firstFigure = sortFigures[first];
      final double? secondFigure = sortFigures[second];
      if (firstFigure == null || secondFigure == null) {
        if (firstFigure == secondFigure)
          return first.name.compareTo(second.name);
        return firstFigure == null ? 1 : -1;
      }
      final int byFigure = _isSortDescending
          ? secondFigure.compareTo(firstFigure)
          : firstFigure.compareTo(secondFigure);
      return byFigure != 0 ? byFigure : first.name.compareTo(second.name);
    });
  }

  /// [city]'s number in [column], null while it is still loading.
  double? _figureOf(WidgetRef ref, City city, _RowColumn column) {
    if (column == _RowColumn.yearScore) {
      return ref.watch(cityPastYearScoreProvider(city)).value;
    }
    final CityTrend? trend = ref.watch(cityFeelsLikeTrendProvider(city)).value;
    return trend == null ? null : column.figureIn(trend);
  }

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
enum _ColumnGroup({required final String label, final String? explanation}) {
  conditions(label: 'Conditions'),
  score(label: 'Score'),
  averageTemperature(
    label: 'Avg temp',
    explanation:
        'Day is the average temperature from 10am to 8pm. '
        'Night is the average from 8pm to 10am.\n\n'
        'Weather data by Open-Meteo.com (CC BY 4.0)',
  ),
  daylightHours(label: 'Daylight hrs');

  List<_RowColumn> get columns =>
      _RowColumn.values.where((column) => column.group == this).toList();
}

enum _RowColumn({
  required final String label,
  required final String widestFigure,
  required final _ColumnGroup group,
  final String? glyphAsset,
}) {
  feelsLike(
    label: 'Feels',
    glyphAsset: 'assets/weather_glyphs/thermometer_3d.png',
    widestFigure: '100°',
    group: _ColumnGroup.conditions,
  ),
  rain(
    label: 'Rain',
    glyphAsset: 'assets/weather_glyphs/droplet_3d.png',
    widestFigure: '19.9 in',
    group: _ColumnGroup.conditions,
  ),
  dayAverage(
    label: 'Day',
    glyphAsset: 'assets/weather_glyphs/sun_with_face_3d.png',
    widestFigure: '100°',
    group: _ColumnGroup.averageTemperature,
  ),
  nightAverage(
    label: 'Night',
    glyphAsset: 'assets/weather_glyphs/crescent_moon_3d.png',
    widestFigure: '100°',
    group: _ColumnGroup.averageTemperature,
  ),
  sunnyHours(
    label: 'Sunny',
    glyphAsset: 'assets/weather_glyphs/sun_3d.png',
    widestFigure: '199',
    group: _ColumnGroup.daylightHours,
  ),
  cloudyHours(
    label: 'Cloudy',
    glyphAsset: 'assets/weather_glyphs/cloud_3d.png',
    widestFigure: '199',
    group: _ColumnGroup.daylightHours,
  ),
  rainyHours(
    label: 'Rainy',
    glyphAsset: 'assets/weather_glyphs/cloud_with_rain_3d.png',
    widestFigure: '199',
    group: _ColumnGroup.daylightHours,
  ),
  fortnightScore(label: '14d', widestFigure: '999', group: _ColumnGroup.score),
  yearScore(label: '1y', widestFigure: '9999', group: _ColumnGroup.score);

  static const headerGlyphSize = 20.0;

  /// Whether this column's figures are the bold score figures.
  bool get isScore => group == _ColumnGroup.score;

  /// Sorting by this column puts its highest figure first. Not for a score,
  /// where the lowest is the best.
  bool get startsSortedDescending => !isScore;

  /// This column's number for a city's [trend]; null for the one-year score,
  /// which is not part of the trend.
  double? figureIn(CityTrend trend) {
    final FortnightSummary fortnight = trend.fortnightSummary;
    return switch (this) {
      feelsLike => trend.readingNow.feelsLikeTemperature,
      rain => fortnight.totalPrecipitationInches,
      dayAverage => fortnight.averageDaytimeTemperature,
      nightAverage => fortnight.averageOvernightTemperature,
      sunnyHours => fortnight.sunnyDaylightHours,
      cloudyHours => fortnight.cloudyDaylightHours,
      rainyHours => fortnight.rainyDaylightHours,
      fortnightScore => fortnight.discomfortScore,
      yearScore => null,
    };
  }

  /// [figure] as the table shows it.
  String format(double figure) => switch (this) {
    feelsLike || dayAverage || nightAverage => '${figure.round()}°',
    rain => '${figure.toStringAsFixed(1)} in',
    sunnyHours || cloudyHours || rainyHours => '${figure.round()}',
    fortnightScore || yearScore => '${(figure / 1000).truncate()}',
  };

  static const nameGap = ELayout.spaceSm;
  static const actionsWidth = 80.0;

  /// A phone shows the table tighter than the Mac does: less space between
  /// groups, between rows and inside each row.
  static bool get isCompact => defaultTargetPlatform == TargetPlatform.iOS;

  /// Width of a row's border plus its inner padding.
  static double get rowInset => 1.0 + rowHorizontalPadding;
  static double get rowHorizontalPadding =>
      isCompact ? ELayout.spaceSm : ELayout.spaceMd;
  static double get rowVerticalPadding =>
      isCompact ? ELayout.spaceXs : ELayout.spaceMd;
  static double get rowGap => isCompact ? 2.0 : ELayout.spaceSm;
  static double get groupGap => isCompact ? ELayout.spaceXs : ELayout.spaceLg;
}

/// How wide the name and each figure column are, shared by the header and
/// every row so each figure sits under its label. On a Mac the figure columns
/// are equal. On a phone each is as wide as its widest label or figure at the
/// system text size, so none is mostly blank and none is cut short.
class const _TableLayout({
  required final double nameWidth,
  required final Map<_RowColumn, double> columnFlexes,
}) {
  static const _phoneNarrowestNameWidth = 72.0;
  static const _phoneWidestNameWidth = 160.0;
  static const _phoneColumnPadding = 4.0;
  static const _macNameWidth = 110.0;
  static const _macColumnFlex = 5.0;
  static const _macMinTableWidth = 840.0;
  static const _currentCityStarWidth = ELayout.spaceXs + 12;

  factory of(BuildContext context, List<City> cities) {
    if (!_RowColumn.isCompact) {
      return _TableLayout(
        nameWidth: _macNameWidth,
        columnFlexes: {
          for (final column in _RowColumn.values) column: _macColumnFlex,
        },
      );
    }
    final double widestName = cities
        .map((city) => city.name)
        .widestLaidOutWidthIn(context, EText.label.medium.semibold);
    return _TableLayout(
      nameWidth: (widestName + _currentCityStarWidth).clamp(
        _phoneNarrowestNameWidth,
        _phoneWidestNameWidth,
      ),
      columnFlexes: {
        for (final column in _RowColumn.values)
          column:
              math.max(
                column.glyphAsset == null
                    ? column.label.laidOutWidthIn(context, EText.caption)
                    : _RowColumn.headerGlyphSize,
                column.widestFigure.laidOutWidthIn(
                  context,
                  column.isScore ? EText.label.medium.bold : EText.label.medium,
                ),
              ) +
              _phoneColumnPadding,
      },
    );
  }

  int groupFlex(_ColumnGroup group) =>
      group.columns.sumBy((column) => columnFlexes[column]!).round();

  /// Narrowest width at which the figures stay readable; a narrower screen
  /// scrolls the table sideways.
  double get minTableWidth {
    if (!_RowColumn.isCompact) return _macMinTableWidth;
    return nameWidth +
        _RowColumn.nameGap +
        _RowColumn.actionsWidth +
        2 * _RowColumn.rowInset +
        columnFlexes.values.sum +
        (_ColumnGroup.values.length - 1) * _RowColumn.groupGap;
  }

  /// The columns laid out in their groups, a gap between groups.
  /// [headingFor], when given, puts a title over each group.
  Widget groupedColumns({
    required Widget Function(_RowColumn column) cellFor,
    Widget Function(_ColumnGroup group)? headingFor,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final group in _ColumnGroup.values)
          Expanded(
            flex: groupFlex(group),
            child: Padding(
              padding: EdgeInsets.only(
                left: group == _ColumnGroup.values.first
                    ? 0
                    : _RowColumn.groupGap,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (headingFor != null) headingFor(group),
                  Row(
                    children: [
                      for (final column in group.columns)
                        Expanded(
                          flex: columnFlexes[column]!.round(),
                          child: cellFor(column),
                        ),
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

/// Group titles and column labels, shown once above the rows. Tapping a column
/// label orders the rows by that column; the ordering column shows an arrow
/// pointing the way the figures run, down for highest first.
class const _RowColumnHeader({
  required final _TableLayout tableLayout,
  required final ScrollController tableScrollController,
  required final _RowColumn sortColumn,
  required final bool isSortDescending,
  required final ValueChanged<_RowColumn> onColumnSelected,
}) extends StatelessWidget {
  static const _sortArrowSize = 10.0;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: _RowColumn.rowInset,
        right: _RowColumn.rowInset,
        bottom: ELayout.spaceXs,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          SizedBox(width: tableLayout.nameWidth + _RowColumn.nameGap),
          Expanded(
            child: _ClippedAtPinnedNames(
              tableScrollController: tableScrollController,
              child: tableLayout.groupedColumns(
                headingFor: _groupTitle,
                cellFor: _columnLabel,
              ),
            ),
          ),
          const SizedBox(width: _RowColumn.actionsWidth),
        ],
      ),
    );
  }

  /// A column's picture where it has one, else its label, over the sort arrow
  /// (its room is kept on every column so the header does not jump when the
  /// ordering changes). Right-aligned like the figures beneath it.
  Widget _columnLabel(_RowColumn column) {
    final bool isSortColumn = column == sortColumn;
    return Tooltip(
      message: 'Sort by ${column.label}',
      child: InkWell(
        onTap: () => onColumnSelected(column),
        borderRadius: ELayout.borderRadius(ELayout.radiusSm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            _columnTitle(column, isSortColumn: isSortColumn),
            SizedBox(
              height: _sortArrowSize,
              child: isSortColumn
                  ? Icon(
                      isSortDescending
                          ? Icons.arrow_downward
                          : Icons.arrow_upward,
                      size: _sortArrowSize,
                      color: EColors.accentGlow,
                    )
                  : null,
            ),
          ],
        ),
      ),
    );
  }

  Widget _columnTitle(_RowColumn column, {required bool isSortColumn}) {
    if (column.glyphAsset == null) {
      return Text(
        column.label,
        textAlign: TextAlign.right,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: EText.caption.copyWith(
          color: isSortColumn ? EColors.accentGlow : null,
        ),
      );
    }
    return Semantics(
      label: column.label,
      excludeSemantics: true,
      child: Text.rich(
        TextSpan(
          children: [
            WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: Image.asset(
                column.glyphAsset!,
                width: _RowColumn.headerGlyphSize,
                height: _RowColumn.headerGlyphSize,
              ),
            ),
          ],
        ),
        textAlign: TextAlign.right,
        maxLines: 1,
        style: EText.caption,
      ),
    );
  }

  Widget _groupTitle(_ColumnGroup group) {
    final String? explanation = group.explanation;
    final Text title = Text.rich(
      TextSpan(
        children: [
          TextSpan(text: group.label),
          if (explanation != null)
            const WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: Padding(
                padding: EdgeInsets.only(left: 2),
                child: Icon(
                  Icons.info_outline,
                  size: 11,
                  color: EColors.textSecondary,
                ),
              ),
            ),
        ],
      ),
      textAlign: TextAlign.center,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: EText.caption.copyWith(color: EColors.textSecondary),
    );
    return Container(
      margin: const EdgeInsets.only(bottom: ELayout.spaceXs),
      padding: const EdgeInsets.only(bottom: 2),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: EColors.border)),
      ),
      child: explanation == null
          ? title
          : Tooltip(
              message: explanation,
              triggerMode: TooltipTriggerMode.tap,
              child: title,
            ),
    );
  }
}

class const _CityRow({
  required final _TableLayout tableLayout,
  required final ScrollController tableScrollController,
  required final City city,
  required final bool isCurrent,
  required final bool isOnChart,
  required final Color chartLineColor,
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
      onDoubleActivated: () => ref
          .read(savedCitiesProvider.notifier)
          .setHiddenFromChart(city, isHidden: isOnChart),
      padding: EdgeInsets.symmetric(
        horizontal: _RowColumn.rowHorizontalPadding,
        vertical: _RowColumn.rowVerticalPadding,
      ),
      gap: _RowColumn.nameGap,
      leadingWidth: tableLayout.nameWidth,
      leading: const SizedBox.shrink(),
      trailing: Row(
        children: [
          Expanded(
            child: _ClippedAtPinnedNames(
              tableScrollController: tableScrollController,
              child: tableLayout.groupedColumns(
                cellFor: (column) => _cell(column, trendAsync, yearScoreAsync),
              ),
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
                  style: IconButton.styleFrom(
                    minimumSize: const Size(26, 26),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onPressed: () =>
                      ref.read(savedCitiesProvider.notifier).removeCity(city),
                  icon: const Icon(
                    Icons.delete_outline,
                    size: 15,
                    color: EColors.textMuted,
                  ),
                ),
                ELayout.hSpace.xs,
                ChartVisibilityToggle(
                  cityName: city.name,
                  isOnChart: isOnChart,
                  lineColor: chartLineColor,
                  onChanged: (isNowOnChart) => ref
                      .read(savedCitiesProvider.notifier)
                      .setHiddenFromChart(city, isHidden: !isNowOnChart),
                ),
                ELayout.hSpace.xs,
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
    final Widget rowWithPinnedName = Stack(
      children: [
        row,
        Positioned.fill(
          child: IgnorePointer(
            child: _PinnedNamePanel(
              tableScrollController: tableScrollController,
              width:
                  _RowColumn.rowInset +
                  tableLayout.nameWidth +
                  _RowColumn.nameGap,
              child: _cityName(),
            ),
          ),
        ),
      ],
    );
    return MouseRegion(
      onEnter: (_) => onHoverChanged(true),
      onExit: (_) => onHoverChanged(false),
      child: isCurrent ? _tintedWhite(rowWithPinnedName) : rowWithPinnedName,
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
    final double? figure = column == _RowColumn.yearScore
        ? yearScoreAsync.value
        : trendAsync.value == null
        ? null
        : column.figureIn(trendAsync.requireValue);
    if (figure == null) return const SizedBox.shrink();
    return Text(
      column.format(figure),
      textAlign: TextAlign.right,
      maxLines: 1,
      style: column.isScore
          ? EText.label.medium.bold.copyWith(color: _scoreColorOf(column))
          : EText.label.medium.copyWith(
              color: _temperatureColor(column, trendAsync.requireValue),
            ),
    );
  }

  Color? _scoreColorOf(_RowColumn scoreColumn) =>
      scoreColumn == _RowColumn.yearScore
      ? yearScoreColor
      : fortnightScoreColor;

  /// A temperature column's figure, colored as the chart colors that
  /// temperature; null for other columns. Feels-like follows whether it is
  /// daytime in the city right now.
  Color? _temperatureColor(_RowColumn column, CityTrend trend) =>
      switch (column) {
        _RowColumn.feelsLike => ComfortPeriod.atHour(
          trend.readingNow.time.hour,
        ).colorOf(trend.readingNow.feelsLikeTemperature),
        _RowColumn.dayAverage => ComfortPeriod.daytime.colorOf(
          trend.fortnightSummary.averageDaytimeTemperature,
        ),
        _RowColumn.nightAverage => ComfortPeriod.overnight.colorOf(
          trend.fortnightSummary.averageOvernightTemperature,
        ),
        _ => null,
      };
}

/// How far the table is scrolled sideways; zero while it fits and does not scroll.
extension _TableScrolledBy on ScrollController {
  double get scrolledBy => hasClients ? offset : 0.0;
}

/// A row's city name on its own raised panel at the table's left edge. The
/// panel stays there while the table scrolls sideways under it, with a divider
/// and a shadow on its right edge so the figures read as sliding beneath it.
/// On a phone the panel is always raised. Elsewhere it appears only once the
/// table has scrolled, so a table that fits keeps its plain rows. [width]
/// reaches to where the figure columns begin.
class const _PinnedNamePanel({
  required final ScrollController tableScrollController,
  required final double width,
  required final Widget child,
}) extends StatelessWidget {
  static const _scrollDistanceToFullyRaised = 16.0;
  static const _shadowWidth = 8.0;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: tableScrollController,
      child: child,
      builder: (context, pinnedName) {
        final double scrolledBy = tableScrollController.scrolledBy;
        final double scrolledAmount =
            (scrolledBy / _scrollDistanceToFullyRaised).clamp(0.0, 1.0);
        final double raised = _RowColumn.isCompact ? 1.0 : scrolledAmount;
        return Transform.translate(
          offset: Offset(scrolledBy, 0),
          child: Align(
            alignment: Alignment.centerLeft,
            child: SizedBox(
              height: double.infinity,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _namePanel(raised, pinnedName!),
                  _dividerAndShadow(raised, scrolledAmount),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _namePanel(double raised, Widget pinnedName) {
    return SizedBox(
      width: width,
      height: double.infinity,
      child: ClipRRect(
        borderRadius: BorderRadius.horizontal(
          left: ELayout.borderRadiusXl.topLeft,
        ),
        child: ColoredBox(
          color: EColors.surfaceRaised.withValues(alpha: 0.8 * raised),
          child: Padding(
            padding: EdgeInsets.only(left: _RowColumn.rowInset),
            child: Align(alignment: Alignment.centerLeft, child: pinnedName),
          ),
        ),
      ),
    );
  }

  Widget _dividerAndShadow(double raised, double shadowStrength) {
    return Row(
      children: [
        SizedBox(
          width: 1,
          height: double.infinity,
          child: ColoredBox(color: EColors.border.withValues(alpha: raised)),
        ),
        Container(
          width: _shadowWidth,
          height: double.infinity,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                Colors.black.withValues(alpha: 0.35 * shadowStrength),
                Colors.transparent,
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Figure columns scroll with the table but are cut off where the pinned city
/// name ends, so they pass under the name instead of over it. The columns
/// start right after the name, so that edge is exactly the scrolled distance
/// from the columns' own left edge.
class const _ClippedAtPinnedNames({
  required final ScrollController tableScrollController,
  required final Widget child,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => ClipRect(
    clipper: _PastScrollOffsetClipper(tableScrollController),
    child: child,
  );
}

class _PastScrollOffsetClipper(final ScrollController tableScrollController)
    extends CustomClipper<Rect> {
  this : super(reclip: tableScrollController);

  @override
  Rect getClip(Size size) => Rect.fromLTRB(
    tableScrollController.scrolledBy,
    0,
    size.width,
    size.height,
  );

  @override
  bool shouldReclip(_PastScrollOffsetClipper oldClipper) =>
      oldClipper.tableScrollController != tableScrollController;
}
