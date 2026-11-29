import 'dart:math' as math;

import 'package:ethan_ui/ethan_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../model/city_forecast.dart';

enum PrecipitationKind({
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
        PrecipitationKind.snow.minMarkedInchesPerHour;
    return switch (this) {
      rain => isSnowing ? 0 : reading.precipitationInches,
      snow => reading.snowfallInches,
    };
  }
}

/// Thickens a city's line into a diagonally striped swell wherever [kind]
/// falls: wider for a heavier hourly rate, tapering to nothing at the edges
/// of each stretch.
class PrecipitationSwellsOnLine({
  required final PrecipitationKind kind,
  required final List<HourlyTrendReading> readings,
  required final Color cityColor,
  required final double opacity,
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
      Paint()..color = _swellColor.withValues(alpha: 0.22 * opacity),
    );
    canvas.save();
    canvas.clipPath(swell);
    final Rect bounds = swell.getBounds();
    final stripePaint = Paint()
      ..color = _swellColor.withValues(alpha: 0.9 * opacity)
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
