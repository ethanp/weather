import 'dart:math' as math;

import 'package:ethan_ui/ethan_ui.dart';
import 'package:ethan_utils/ethan_utils.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../model/city.dart';
import '../model/city_forecast.dart';
import '../providers/weather_providers.dart';

/// Feels-like temperature of every saved city, past 7 days through next 7,
/// one line per city on a shared time axis with a mark at the present.
class const FeelsLikePortfolioChart({required final List<City> cities})
    extends ConsumerWidget {
  static const _chartHeight = 220.0;
  static const _leftPadding = 40.0;

  static const _cityColors = [
    EColors.accentGlow,
    EColors.warning,
    EColors.success,
    EColors.pending,
    EColors.danger,
    EColors.mono,
  ];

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

  Widget _chart(Map<City, List<HourlyTrendReading>> readingsByCity) {
    final allReadings = readingsByCity.values.expand((readings) => readings);
    final DateTime start = allReadings
        .map((reading) => reading.time)
        .reduce((earliest, time) => time.isBefore(earliest) ? time : earliest);
    final DateTime end = allReadings
        .map((reading) => reading.time)
        .reduce((latest, time) => time.isAfter(latest) ? time : latest);
    final DateTime now = DateTime.now();
    final cityList = readingsByCity.keys.toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        EChartLegend(
          entries: [
            for (var index = 0; index < cityList.length; index++)
              _legendEntry(
                cityList[index],
                readingsByCity[cityList[index]]!,
                index,
                now,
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
                    child: EDitheredGradient(
                      gradient: _ComfortTint.gradientFor(valueScale),
                    ),
                  ),
                  EChart<DateTime>(
                    series: [
                      for (var index = 0; index < cityList.length; index++)
                        EChartSeries.line(
                          id: cityList[index].name,
                          color: _cityColors[index % _cityColors.length],
                          points: [
                            for (final reading
                                in readingsByCity[cityList[index]]!)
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
                            readings: readingsByCity[cityList[index]]!,
                            cityColor: _cityColors[index % _cityColors.length],
                          ),
                      _NowMarker(now),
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
      ],
    );
  }

  EChartLegendEntry _legendEntry(
    City city,
    List<HourlyTrendReading> readings,
    int index,
    DateTime now,
  ) {
    final Color color = _cityColors[index % _cityColors.length];
    final HourlyTrendReading feelsLikeNow = readings.reduce(
      (closest, reading) =>
          reading.time.difference(now).abs() <
              closest.time.difference(now).abs()
          ? reading
          : closest,
    );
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

/// A vertical dotted rule at the present, dividing past from forecast.
class _NowMarker(final DateTime now) extends EChartAnnotation {
  @override
  void paint(Canvas canvas, EChartPlot plot) {
    final double markerX = plot.xForDate(now);
    final markerPaint = Paint()
      ..color = EColors.textMuted
      ..strokeWidth = 1;
    for (double y = plot.top; y < plot.bottom; y += 6) {
      canvas.drawLine(
        Offset(markerX, y),
        Offset(markerX, math.min(y + 3, plot.bottom)),
        markerPaint,
      );
    }
  }
}

/// How the temperature feels, as a backdrop tint: white at 0°, blue at 40°,
/// green from 65° to 85° (the comfortable range), red at 105°, with a smooth
/// blend between those points.
abstract final class _ComfortTint() {
  static const _tintAlpha = 0.32;
  static const _gradientSampleDegrees = 1.0;

  static const _anchors = [
    _TintAnchor(degrees: 0, color: Color(0xFFFFFFFF)),
    _TintAnchor(degrees: 40, color: Color(0xFF3B82F6)),
    _TintAnchor(degrees: 65, color: EColors.success),
    _TintAnchor(degrees: 85, color: EColors.success),
    _TintAnchor(degrees: 105, color: EColors.danger),
  ];

  /// Warm at the top of the plot, cold at the bottom, matching [valueScale].
  static LinearGradient gradientFor(EChartValueScale valueScale) {
    final double scaleMin = valueScale.min;
    final double scaleMax = valueScale.max;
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
      colors: sampledDegrees.mapL(_tintAt),
      stops: sampledDegrees.mapL(
        (degrees) => (degrees - scaleMin) / (scaleMax - scaleMin),
      ),
    );
  }

  /// Blends between the two anchors around [degrees]; beyond the first or
  /// last anchor the tint stays at that anchor's color.
  static Color _tintAt(double degrees) {
    if (degrees <= _anchors.first.degrees) {
      return _anchors.first.color.withValues(alpha: _tintAlpha);
    }
    for (var index = 1; index < _anchors.length; index++) {
      final warmer = _anchors[index];
      if (degrees > warmer.degrees) continue;
      final cooler = _anchors[index - 1];
      final double blend =
          (degrees - cooler.degrees) / (warmer.degrees - cooler.degrees);
      return Color.lerp(
        cooler.color,
        warmer.color,
        blend,
      )!.withValues(alpha: _tintAlpha);
    }
    return _anchors.last.color.withValues(alpha: _tintAlpha);
  }
}

class const _TintAnchor({
  required final double degrees,
  required final Color color,
});
