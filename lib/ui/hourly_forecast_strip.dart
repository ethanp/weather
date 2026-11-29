import 'package:ethan_ui/ethan_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../model/city_forecast.dart';

/// The next hours as a horizontal strip; the first entry is labeled "Now".
class const HourlyForecastStrip({required final List<HourlyForecast> hourly})
    extends StatelessWidget {
  static final DateFormat _hourFormat = DateFormat.j();

  /// Rain chances under this are noise on a strip; leave the line empty.
  static const _minShownPrecipitationPercent = 10;

  @override
  Widget build(BuildContext context) {
    return ECard(
      padding: const EdgeInsets.symmetric(vertical: ELayout.spaceMd),
      child: SizedBox(
        height: 104,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: ELayout.spaceMd),
          itemCount: hourly.length,
          separatorBuilder: (_, _) => const SizedBox(width: ELayout.spaceLg),
          itemBuilder: (context, index) => _hourColumn(hourly[index], index),
        ),
      ),
    );
  }

  Widget _hourColumn(HourlyForecast hour, int index) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          index == 0 ? 'Now' : _hourFormat.format(hour.time),
          style: EText.caption,
        ),
        Icon(
          hour.condition.icon(isDay: hour.isDay),
          size: 22,
          color: EColors.accentGlow,
        ),
        Text(
          hour.precipitationProbabilityPercent >= _minShownPrecipitationPercent
              ? '${hour.precipitationProbabilityPercent}%'
              : '',
          style: EText.caption.copyWith(color: EColors.pending),
        ),
        Text('${hour.temperature.round()}°', style: EText.label.medium),
      ],
    );
  }
}
