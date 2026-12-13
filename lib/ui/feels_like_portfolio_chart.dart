import 'dart:math' as math;

import 'package:ethan_ui/ethan_ui.dart';
import 'package:ethan_utils/ethan_utils.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../model/city.dart';
import '../model/city_forecast.dart';
import '../model/comfort_period.dart';
import '../providers/weather_providers.dart';
import 'comfort_period_color.dart';
import 'precipitation_swells_on_line.dart';

/// Feels-like temperature of every saved city, past 7 days through next 7,
/// one line per city.
///
/// Each line runs on its own city's wall clock, not the device's, so every
/// city's 10am to 8pm lines up in the same columns. Because the cities are
/// hours apart in real time, a dot on each line marks where that city is now.
///
/// The time axis is stretched around now: the further a time is from now, the
/// more squeezed it is, since the times near now matter most.
///
/// [cities] lists every saved city, the current city first. Its line is the
/// only gold one and is drawn fatter than the rest. Each city's color follows
/// its place in [cities], so switching another city off the chart leaves the
/// remaining lines their colors. [hiddenCities] are left off the chart.
///
/// While [highlightedCity] is set (the pointer is over its row), its line is
/// drawn thicker and every other city fades.
class const FeelsLikePortfolioChart({
  required final List<City> cities,
  final Set<City> hiddenCities = const {},
  final City? highlightedCity,
}) extends ConsumerWidget {
  static const _chartHeight = 220.0;
  static const _leftPadding = 40.0;

  static const _currentCityColor = EColors.warning;
  static const _currentCityStrokeWidth = 2.8;
  static const _otherCityStrokeWidth = 1.2;
  static const _highlightedExtraStrokeWidth = 1.8;

  /// How much of a city's line, swells, dot and legend entry shows while
  /// another city is highlighted.
  static const _fadedOpacity = 0.2;

  /// Gold is the current city's alone and white is snow's, so no other
  /// city line may use either.
  static const _reservedColors = [_currentCityColor, EColors.mono];

  /// The line color of the city at [index] in a chart's `cities`.
  static Color lineColorOfCityAt(int index) => index == 0
      ? _currentCityColor
      : EChartSeriesColors.at(index - 1, reserved: _reservedColors);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trendsByCity = {
      for (final city in cities)
        if (!hiddenCities.contains(city))
          city: ref.watch(cityFeelsLikeTrendProvider(city)),
    };
    final error = trendsByCity.values
        .where((trendAsync) => trendAsync.hasError)
        .firstOrNull
        ?.error;
    return ECard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _title(),
          ELayout.vSpace.sm,
          if (trendsByCity.isEmpty)
            const SizedBox(
              height: _chartHeight,
              child: EEmptyState(
                title: 'No cities on the chart',
                message: 'Switch a city on in the table below.',
                icon: Icons.visibility_off_outlined,
              ),
            )
          else if (error != null)
            SizedBox(
              height: _chartHeight,
              child: EEmptyState(
                title: 'Could not load the trend',
                message: '$error',
                icon: Icons.cloud_off,
              ),
            )
          else if (trendsByCity.values.any(
            (trendAsync) => !trendAsync.hasValue,
          ))
            const SizedBox(
              height: _chartHeight,
              child: ELoadingState(message: 'Loading trend …'),
            )
          else
            _chart({
              for (final entry in trendsByCity.entries)
                entry.key: entry.value.requireValue,
            }),
        ],
      ),
    );
  }

  Color _lineColorOf(City city) => lineColorOfCityAt(cities.indexOf(city));

  /// The title, with an info icon whose tooltip says how to read the rain and
  /// snow swells on the lines.
  Widget _title() {
    return Tooltip(
      message:
          'Striped swell on a line = rain, or snow in white. '
          'Wider is heavier.',
      triggerMode: TooltipTriggerMode.tap,
      child: Text.rich(
        const TextSpan(
          children: [
            TextSpan(text: 'Feels like · past week to next week'),
            WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: Padding(
                padding: EdgeInsets.only(left: 4),
                child: Icon(
                  Icons.info_outline,
                  size: 14,
                  color: EColors.textSecondary,
                ),
              ),
            ),
          ],
        ),
        style: EText.cardTitle,
      ),
    );
  }

  Widget _chart(Map<City, CityTrend> trendsByCity) {
    final allReadings = trendsByCity.values.expand((trend) => trend.readings);
    final DateTime start = allReadings
        .map((reading) => reading.time)
        .reduce((earliest, time) => time.isBefore(earliest) ? time : earliest);
    final DateTime end = allReadings
        .map((reading) => reading.time)
        .reduce((latest, time) => time.isAfter(latest) ? time : latest);
    final cityList = trendsByCity.keys.toList();
    final City? plottedHighlightedCity = cityList.contains(highlightedCity)
        ? highlightedCity
        : null;
    // Dates far from now are squeezed together; the current city's now is the
    // one the chart is centered on.
    final dateFocus = EChartDateFocus(
      date: trendsByCity[cityList.first]!.readingNow.time,
    );
    double opacityOfCityAt(int index) =>
        plottedHighlightedCity == null ||
            cityList[index] == plottedHighlightedCity
        ? 1
        : _fadedOpacity;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        EChartLegend(
          entries: [
            for (var index = 0; index < cityList.length; index++)
              _legendEntry(
                cityList[index],
                trendsByCity[cityList[index]]!,
                dimmed: opacityOfCityAt(index) < 1,
              ),
          ],
        ),
        ELayout.vSpace.sm,
        SizedBox(
          height: _chartHeight,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final valueScale = _temperatureScale(allReadings);
              final plot = EChartPlot(
                size: Size(constraints.maxWidth, constraints.maxHeight),
                start: start,
                end: end,
                valueScale: valueScale,
                leftPadding: _leftPadding,
                dateFocus: dateFocus,
              );
              return Stack(
                children: [
                  Positioned.fromRect(
                    rect: Rect.fromLTRB(
                      plot.left,
                      plot.top,
                      plot.right,
                      plot.bottom,
                    ),
                    child: _comfortByTimeOfDay(plot, valueScale),
                  ),
                  EChart<DateTime>(
                    series: [
                      for (var index = 0; index < cityList.length; index++)
                        EChartSeries.line(
                          id: cityList[index].name,
                          color: _lineColorOf(cityList[index])
                              .withValues(alpha: opacityOfCityAt(index)),
                          strokeWidth:
                              (cityList[index] == cities.first
                                  ? _currentCityStrokeWidth
                                  : _otherCityStrokeWidth) +
                              (cityList[index] == plottedHighlightedCity
                                  ? _highlightedExtraStrokeWidth
                                  : 0),
                          points: [
                            for (final reading
                                in trendsByCity[cityList[index]]!.readings)
                              EChartPoint<DateTime>(
                                date: reading.time,
                                value: reading.feelsLikeTemperature,
                                id: reading.time,
                              ),
                          ],
                        ),
                    ],
                    valueScale: valueScale,
                    start: start,
                    end: end,
                    leftPadding: _leftPadding,
                    dateFocus: dateFocus,
                    annotations: [
                      for (var index = 0; index < cityList.length; index++)
                        for (final kind in PrecipitationKind.values)
                          PrecipitationSwellsOnLine(
                            kind: kind,
                            readings: trendsByCity[cityList[index]]!.readings,
                            cityColor: _lineColorOf(cityList[index]),
                            opacity: opacityOfCityAt(index),
                          ),
                      for (var index = 0; index < cityList.length; index++)
                        _CityNowDot(
                          readingNow: trendsByCity[cityList[index]]!.readingNow,
                          color: _lineColorOf(cityList[index]),
                          opacity: opacityOfCityAt(index),
                        ),
                    ],
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  /// Each stretch of the plot tinted by the daytime comfort band by day and the
  /// overnight one by night, fading from one to the other around 10am and 8pm.
  /// Times are each city's own clock, so the bands are the same for all lines.
  Widget _comfortByTimeOfDay(EChartPlot plot, EChartValueScale valueScale) {
    return Stack(
      fit: StackFit.expand,
      children: [
        for (final period in ComfortPeriod.values)
          ShaderMask(
            blendMode: BlendMode.dstIn,
            shaderCallback: _TimeOfDayFade(
              plot: plot,
              period: period,
            ).createShader,
            child: EDitheredGradient(gradient: period.gradientFor(valueScale)),
          ),
      ],
    );
  }

  EChartLegendEntry _legendEntry(
    City city,
    CityTrend trend, {
    required bool dimmed,
  }) {
    final Color color = _lineColorOf(city);
    final HourlyTrendReading feelsLikeNow = trend.readingNow;
    return EChartLegendEntry(
      dimmed: dimmed,
      swatch: Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
      label: city.name,
      value: '${feelsLikeNow.feelsLikeTemperature.round()}°',
      labelStyle: EText.caption.copyWith(color: color),
      valueStyle: EText.caption.copyWith(
        color: color,
        fontWeight: FontWeight.w600,
      ),
    );
  }

  /// Gridlines every 10°, or every 20° when the span is wide.
  EChartValueScale _temperatureScale(Iterable<HourlyTrendReading> readings) {
    final double coldest = readings
        .map((reading) => reading.feelsLikeTemperature)
        .reduce(math.min);
    final double warmest = readings
        .map((reading) => reading.feelsLikeTemperature)
        .reduce(math.max);
    final double tickStep = warmest - coldest > 70 ? 20 : 10;
    final double scaleMin = (coldest / tickStep).floor() * tickStep;
    final double scaleMax = (warmest / tickStep).ceil() * tickStep;
    return EChartValueScale(
      min: scaleMin,
      max: scaleMax,
      ticks: [
        for (var tick = scaleMin; tick <= scaleMax; tick += tickStep) tick,
      ],
      tickSuffix: '°',
    );
  }
}

/// A dot on a city's line at the reading nearest the time it is there now,
/// ringed in the panel's dark so it reads over any tint.
class _CityNowDot({
  required final HourlyTrendReading readingNow,
  required final Color color,
  required final double opacity,
}) extends EChartAnnotation {
  static const _radius = 4.5;

  @override
  void paint(Canvas canvas, EChartPlot plot) {
    final center = Offset(
      plot.xForDate(readingNow.time),
      plot.yForValue(readingNow.feelsLikeTemperature),
    );
    canvas.drawCircle(
      center,
      _radius + 1.5,
      Paint()..color = EColors.background.withValues(alpha: opacity),
    );
    canvas.drawCircle(
      center,
      _radius,
      Paint()..color = color.withValues(alpha: opacity),
    );
  }
}

/// The backdrop gradient for a [ComfortPeriod]: its [ComfortPeriodColor]s,
/// translucent so the lines show through.
extension _ComfortPeriodTint on ComfortPeriod {
  static const _tintAlpha = 0.32;

  /// Warm at the top of the plot, cold at the bottom, matching [valueScale].
  /// One color stop per anchor of the color ramp in view (plus the scale's two
  /// ends), which reproduces the ramp exactly with at most
  /// `DitheredGradientUniforms.maxColors` stops.
  LinearGradient gradientFor(EChartValueScale valueScale) {
    final double scaleMin = valueScale.min;
    final double scaleMax = valueScale.max;
    final anchorDegreesInScale = colorAnchorDegrees
        .where((degrees) => degrees > scaleMin && degrees < scaleMax)
        .toList();
    final sampledDegrees = [scaleMin, ...anchorDegreesInScale, scaleMax];
    return LinearGradient(
      begin: Alignment.bottomCenter,
      end: Alignment.topCenter,
      colors: sampledDegrees.mapL(
        (degrees) => colorOf(degrees).withValues(alpha: _tintAlpha),
      ),
      stops: sampledDegrees.mapL(
        (degrees) => (degrees - scaleMin) / (scaleMax - scaleMin),
      ),
    );
  }
}

/// How strongly [period]'s tint shows across the plot's width: fully in its
/// own hours, fading out over [_fadeHours] around each 10am and 8pm so the
/// two tints cross-fade instead of meeting at a hard edge.
class _TimeOfDayFade({
  required final EChartPlot plot,
  required final ComfortPeriod period,
}) {
  /// Total length of each cross-fade, centered on 10am and on 8pm.
  static const _fadeHours = 4.0;

  Shader createShader(Rect bounds) {
    final fractions = <double>{0, 1};
    for (
      var day = plot.dateForX(plot.left).startOfDay.shiftedByDays(-1);
      day.isBefore(plot.dateForX(plot.right).add(const Duration(days: 1)));
      day = day.shiftedByDays(1)
    ) {
      for (final boundaryHour in [
        ComfortPeriod.daytimeFirstHour,
        ComfortPeriod.daytimeEndHour,
      ]) {
        for (final fadeEdge in [-_fadeHours / 2, _fadeHours / 2]) {
          final double fraction =
              (plot.xForDate(
                    DateTime(
                      day.year,
                      day.month,
                      day.day,
                      boundaryHour,
                    ).add(Duration(minutes: (fadeEdge * 60).round())),
                  ) -
                  plot.left) /
              plot.width;
          if (fraction > 0 && fraction < 1) fractions.add(fraction);
        }
      }
    }
    final stops = fractions.toList()..sort();
    return LinearGradient(
      stops: stops,
      colors: stops.mapL(
        (fraction) => Color.fromRGBO(
          255,
          255,
          255,
          _weightAt(plot.dateForX(plot.left + fraction * plot.width)),
        ),
      ),
    ).createShader(bounds);
  }

  /// 1 where [period]'s tint shows fully, 0 where it does not show.
  double _weightAt(DateTime moment) {
    final double hourOfDay =
        moment.hour + moment.minute / 60 + moment.second / 3600;
    final double halfFade = _fadeHours / 2;
    final double daytimeWeight = math.min(
      ((hourOfDay - (ComfortPeriod.daytimeFirstHour - halfFade)) / _fadeHours)
          .clamp(0.0, 1.0),
      (((ComfortPeriod.daytimeEndHour + halfFade) - hourOfDay) / _fadeHours)
          .clamp(0.0, 1.0),
    );
    return switch (period) {
      ComfortPeriod.daytime => daytimeWeight,
      ComfortPeriod.overnight => 1 - daytimeWeight,
    };
  }
}
