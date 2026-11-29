import 'dart:math' as math;

import 'package:ethan_ui/ethan_ui.dart';
import 'package:ethan_utils/ethan_utils.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../model/city.dart';
import '../model/city_forecast.dart';
import '../model/comfort_period.dart';
import '../providers/weather_providers.dart';

/// Feels-like temperature of every saved city, past 7 days through next 7,
/// one line per city.
///
/// Each line runs on its own city's wall clock, not the device's, so every
/// city's 10am to 8pm lines up in the same columns. Because the cities are
/// hours apart in real time, a dot on each line marks where that city is now.
///
/// [cities] lists the current city first. Its line is the only gold one and
/// is drawn fatter than the rest.
class const FeelsLikePortfolioChart({required final List<City> cities})
    extends ConsumerWidget {
  static const _chartHeight = 220.0;
  static const _leftPadding = 40.0;

  static const _currentCityColor = EColors.warning;
  static const _currentCityStrokeWidth = 2.8;
  static const _otherCityStrokeWidth = 1.2;

  /// Gold is the current city's alone and white is snow's, so no other
  /// city line may use either.
  static const _reservedColors = [_currentCityColor, EColors.mono];

  static Color _colorOfCityAt(int index) => index == 0
      ? _currentCityColor
      : EChartSeriesColors.at(index - 1, reserved: _reservedColors);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trendsByCity = {
      for (final city in cities)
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
          Text('Feels like · past week to next week', style: EText.cardTitle),
          const SizedBox(height: ELayout.spaceSm),
          if (error != null)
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

  Widget _chart(Map<City, CityTrend> trendsByCity) {
    final allReadings = trendsByCity.values.expand((trend) => trend.readings);
    final DateTime start = allReadings
        .map((reading) => reading.time)
        .reduce((earliest, time) => time.isBefore(earliest) ? time : earliest);
    final DateTime end = allReadings
        .map((reading) => reading.time)
        .reduce((latest, time) => time.isAfter(latest) ? time : latest);
    final cityList = trendsByCity.keys.toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        EChartLegend(
          entries: [
            for (var index = 0; index < cityList.length; index++)
              _legendEntry(
                cityList[index],
                trendsByCity[cityList[index]]!,
                index,
              ),
          ],
        ),
        const SizedBox(height: ELayout.spaceSm),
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
                          color: _colorOfCityAt(index),
                          strokeWidth: index == 0
                              ? _currentCityStrokeWidth
                              : _otherCityStrokeWidth,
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
                    annotations: [
                      for (var index = 0; index < cityList.length; index++)
                        for (final kind in _PrecipitationKind.values)
                          _PrecipitationSwellsOnLine(
                            kind: kind,
                            readings: trendsByCity[cityList[index]]!.readings,
                            cityColor: _colorOfCityAt(index),
                          ),
                      for (var index = 0; index < cityList.length; index++)
                        _CityNowDot(
                          readingNow: trendsByCity[cityList[index]]!.readingNow,
                          color: _colorOfCityAt(index),
                        ),
                    ],
                  ),
                ],
              );
            },
          ),
        ),
        const SizedBox(height: ELayout.spaceXs),
        Text(
          'Striped swell on a line = rain, or snow in white · wider is heavier',
          style: EText.caption,
        ),
        Text(
          'Each line is on its own city\'s clock; the dot is where that city is now',
          style: EText.caption,
        ),
        Text(
          'Green is comfortable: 70-80° from 10am to 8pm, 55-70° otherwise',
          style: EText.caption,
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

  EChartLegendEntry _legendEntry(City city, CityTrend trend, int index) {
    final Color color = _colorOfCityAt(index);
    final HourlyTrendReading feelsLikeNow = trend.readingNow;
    return EChartLegendEntry(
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

enum _PrecipitationKind({
  required final Color? fixedColor,
  required final double minMarkedInchesPerHour,
  required final double fullWidthInchesPerHour,
}) {
  /// Drawn in the city's own line color. Drizzle under 0.01 in/hr is too light
  /// to mark.
  rain(
    fixedColor: null,
    minMarkedInchesPerHour: 0.01,
    fullWidthInchesPerHour: 0.15,
  ),

  /// Snow is ice-white whatever the city. Depth, not liquid equivalent, so the
  /// scale is wider: 0.5 in/hr of new snow is a heavy fall.
  snow(
    fixedColor: Color(0xFFDCEBFF),
    minMarkedInchesPerHour: 0.05,
    fullWidthInchesPerHour: 0.5,
  );

  /// Inches per hour of this kind falling in [reading]. Hours that are
  /// snowing count as snow, not rain, so one hour never draws both swells.
  double inchesIn(HourlyTrendReading reading) {
    final bool isSnowing =
        reading.snowfallInches >=
        _PrecipitationKind.snow.minMarkedInchesPerHour;
    return switch (this) {
      rain => isSnowing ? 0 : reading.precipitationInches,
      snow => reading.snowfallInches,
    };
  }
}

/// Thickens a city's line into a diagonally striped swell wherever [kind]
/// falls: wider for a heavier hourly rate, tapering to nothing at the edges
/// of each stretch.
class _PrecipitationSwellsOnLine({
  required final _PrecipitationKind kind,
  required final List<HourlyTrendReading> readings,
  required final Color cityColor,
}) extends EChartAnnotation {
  static const _minHalfWidth = 2.5;
  static const _maxHalfWidth = 9.0;
  static const _stripeSpacing = 4.0;

  Color get _swellColor => kind.fixedColor ?? cityColor;

  @override
  void paint(Canvas canvas, EChartPlot plot) {
    var runStart = 0;
    while (runStart < readings.length) {
      if (!_isMarked(runStart)) {
        runStart++;
        continue;
      }
      var runEnd = runStart;
      while (runEnd + 1 < readings.length && _isMarked(runEnd + 1)) {
        runEnd++;
      }
      _paintSwell(canvas, plot, runStart, runEnd);
      runStart = runEnd + 1;
    }
  }

  bool _isMarked(int index) =>
      kind.inchesIn(readings[index]) >= kind.minMarkedInchesPerHour;

  void _paintSwell(Canvas canvas, EChartPlot plot, int runStart, int runEnd) {
    final int firstIndex = math.max(runStart - 1, 0);
    final int lastIndex = math.min(runEnd + 1, readings.length - 1);
    final upperEdge = <Offset>[];
    final lowerEdge = <Offset>[];
    for (var index = firstIndex; index <= lastIndex; index++) {
      final double halfWidth = _isMarked(index) ? _halfWidthAt(index) : 0;
      final double x = plot.xForDate(readings[index].time);
      final double y = plot.yForValue(readings[index].feelsLikeTemperature);
      upperEdge.add(Offset(x, y - halfWidth));
      lowerEdge.add(Offset(x, y + halfWidth));
    }
    final swell = Path()
      ..addPolygon([...upperEdge, ...lowerEdge.reversed], true);
    canvas.drawPath(
      swell,
      Paint()..color = _swellColor.withValues(alpha: 0.22),
    );
    canvas.save();
    canvas.clipPath(swell);
    final Rect bounds = swell.getBounds();
    final stripePaint = Paint()
      ..color = _swellColor.withValues(alpha: 0.9)
      ..strokeWidth = 1;
    for (
      double x = bounds.left - bounds.height;
      x < bounds.right;
      x += _stripeSpacing
    ) {
      canvas.drawLine(
        Offset(x, bounds.bottom),
        Offset(x + bounds.height, bounds.top),
        stripePaint,
      );
    }
    canvas.restore();
  }

  double _halfWidthAt(int index) {
    final double heaviness = math.min(
      kind.inchesIn(readings[index]) / kind.fullWidthInchesPerHour,
      1,
    );
    return _minHalfWidth + (_maxHalfWidth - _minHalfWidth) * heaviness;
  }
}

/// A dot on a city's line at the reading nearest the time it is there now,
/// ringed in the panel's dark so it reads over any tint.
class _CityNowDot({
  required final HourlyTrendReading readingNow,
  required final Color color,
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
      Paint()..color = EColors.background,
    );
    canvas.drawCircle(center, _radius, Paint()..color = color);
  }
}

/// How the backdrop tints around a [ComfortPeriod]'s zone: white at 0°, blue
/// at 40°, green within the zone, red 20° over it.
///
/// White and blue sit at the same temperatures in both periods, so where the
/// day and night tints cross-fade the cold end is identical in both. Anchors
/// that moved with the zone left a grey smear there, from white fading into
/// blue.
extension _ComfortPeriodTint on ComfortPeriod {
  static const _tintAlpha = 0.32;
  static const _gradientSampleDegrees = 1.0;
  static const _whiteDegrees = 0.0;
  static const _blueDegrees = 40.0;
  static const _redDegreesAboveBand = 20.0;

  List<_TintAnchor> get _anchors => [
    const _TintAnchor(degrees: _whiteDegrees, color: Color(0xFFFFFFFF)),
    const _TintAnchor(degrees: _blueDegrees, color: Color(0xFF3B82F6)),
    _TintAnchor(degrees: low, color: EColors.success),
    _TintAnchor(degrees: high, color: EColors.success),
    _TintAnchor(degrees: high + _redDegreesAboveBand, color: EColors.danger),
  ];

  /// Warm at the top of the plot, cold at the bottom, matching [valueScale].
  LinearGradient gradientFor(EChartValueScale valueScale) {
    final double scaleMin = valueScale.min;
    final double scaleMax = valueScale.max;
    final anchors = _anchors;
    final sampledDegrees = [
      for (
        var degrees = scaleMin;
        degrees < scaleMax;
        degrees += _gradientSampleDegrees
      )
        degrees,
      scaleMax,
    ];
    return LinearGradient(
      begin: Alignment.bottomCenter,
      end: Alignment.topCenter,
      colors: sampledDegrees.mapL((degrees) => _tintAt(degrees, anchors)),
      stops: sampledDegrees.mapL(
        (degrees) => (degrees - scaleMin) / (scaleMax - scaleMin),
      ),
    );
  }

  /// Blends between the two anchors around [degrees]; beyond the first or
  /// last anchor the tint stays at that anchor's color.
  static Color _tintAt(double degrees, List<_TintAnchor> anchors) {
    if (degrees <= anchors.first.degrees) {
      return anchors.first.color.withValues(alpha: _tintAlpha);
    }
    for (var index = 1; index < anchors.length; index++) {
      final warmer = anchors[index];
      if (degrees > warmer.degrees) continue;
      final cooler = anchors[index - 1];
      final double blend =
          (degrees - cooler.degrees) / (warmer.degrees - cooler.degrees);
      return Color.lerp(
        cooler.color,
        warmer.color,
        blend,
      )!.withValues(alpha: _tintAlpha);
    }
    return anchors.last.color.withValues(alpha: _tintAlpha);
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

class const _TintAnchor({
  required final double degrees,
  required final Color color,
});
