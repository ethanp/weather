import 'package:ethan_ui/ethan_ui.dart';
import 'package:ethan_utils/ethan_utils.dart';
import 'package:material_ui/material_ui.dart';

import '../model/comfort_period.dart';

/// How a temperature feels, as a color: white at 0°, blue at 40°, green within
/// the period's comfortable zone, red 20° over it, blending between those
/// points. The chart tints its backdrop with these colors and the table
/// colors its temperatures with them, so the two read the same.
///
/// White and blue sit at the same temperatures in both periods, so where the
/// day and night tints cross-fade the cold end is identical in both. Anchors
/// that moved with the zone left a grey smear there, from white fading into
/// blue.
extension ComfortPeriodColor on ComfortPeriod {
  static const _whiteDegrees = 0.0;
  static const _blueDegrees = 40.0;
  static const _redDegreesAboveZone = 20.0;

  List<_ColorAnchor> get _anchors => [
    const _ColorAnchor(degrees: _whiteDegrees, color: Color(0xFFFFFFFF)),
    const _ColorAnchor(degrees: _blueDegrees, color: Color(0xFF3B82F6)),
    _ColorAnchor(degrees: low, color: EColors.success),
    _ColorAnchor(degrees: high, color: EColors.success),
    _ColorAnchor(degrees: high + _redDegreesAboveZone, color: EColors.danger),
  ];

  /// The temperatures where the color changes direction; between two
  /// neighbors it blends in a straight line, so a gradient needs only these.
  List<double> get colorAnchorDegrees =>
      _anchors.mapL((anchor) => anchor.degrees);

  /// Blends between the two anchors around [temperature]; beyond the first or
  /// last anchor the color stays at that anchor's.
  Color colorOf(double temperature) {
    final anchors = _anchors;
    if (temperature <= anchors.first.degrees) return anchors.first.color;
    for (var index = 1; index < anchors.length; index++) {
      final warmer = anchors[index];
      if (temperature > warmer.degrees) continue;
      final cooler = anchors[index - 1];
      return Color.lerp(
        cooler.color,
        warmer.color,
        (temperature - cooler.degrees) / (warmer.degrees - cooler.degrees),
      )!;
    }
    return anchors.last.color;
  }
}

class const _ColorAnchor({
  required final double degrees,
  required final Color color,
});
