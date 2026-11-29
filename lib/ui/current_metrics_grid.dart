import 'package:ethan_ui/ethan_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../model/city_forecast.dart';

/// Tiles for the current readings that are not the headline temperature.
class const CurrentMetricsGrid({
  required final CurrentConditions current,
  required final DailyForecast today,
}) extends StatelessWidget {
  static final DateFormat _clockFormat = DateFormat.jm();
  static const _tileGap = ELayout.spaceSm;

  @override
  Widget build(BuildContext context) {
    final tiles = [
      _MetricTile(
        label: 'Feels like',
        value: '${current.apparentTemperature.round()}°',
      ),
      _MetricTile(label: 'Humidity', value: '${current.humidityPercent}%'),
      _MetricTile(
        label: 'Wind',
        value: '${current.windSpeed.round()} mph',
        caption:
            '${current.windDirectionCompass} · gusts ${current.windGusts.round()}',
      ),
      _MetricTile(
        label: 'Pressure',
        value: '${current.pressureInchesOfMercury.toStringAsFixed(2)} inHg',
      ),
      _MetricTile(
        label: 'UV index',
        value: current.uvIndex.round().toString(),
        caption: 'Max today ${today.uvIndexMax.round()}',
      ),
      _MetricTile(
        label: 'Visibility',
        value: '${current.visibilityMiles.round()} mi',
      ),
      _MetricTile(label: 'Dew point', value: '${current.dewPoint.round()}°'),
      _MetricTile(label: 'Cloud cover', value: '${current.cloudCoverPercent}%'),
      _MetricTile(
        label: 'Precipitation',
        value: '${today.precipitationInches.toStringAsFixed(2)} in',
        caption: 'Forecast today',
      ),
      _MetricTile(label: 'Sunrise', value: _clockFormat.format(today.sunrise)),
      _MetricTile(label: 'Sunset', value: _clockFormat.format(today.sunset)),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final int columnCount = constraints.maxWidth >= 640 ? 4 : 2;
        final double tileWidth =
            (constraints.maxWidth - _tileGap * (columnCount - 1)) / columnCount;
        return Wrap(
          spacing: _tileGap,
          runSpacing: _tileGap,
          children: [
            for (final tile in tiles) SizedBox(width: tileWidth, child: tile),
          ],
        );
      },
    );
  }
}

class const _MetricTile({
  required final String label,
  required final String value,
  final String? caption,
}) extends StatelessWidget {
  /// Tall enough for a label, a value, and a caption, so tiles with and
  /// without a caption line up in a row.
  static const _minHeight = 84.0;

  @override
  Widget build(BuildContext context) {
    return ECard(
      padding: const EdgeInsets.all(ELayout.spaceMd),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: _minHeight),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: EText.caption),
            const SizedBox(height: ELayout.spaceXs),
            Text(value, style: EText.headline.small),
            if (caption != null) Text(caption!, style: EText.caption),
          ],
        ),
      ),
    );
  }
}
