import 'package:ethan_ui/ethan_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart';

import '../model/city_forecast.dart';

class const CurrentConditionsHero({
  required final CurrentConditions current,
  required final DailyForecast today,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return ECard(
      child: Row(
        children: [
          Icon(
            current.condition.icon(isDay: current.isDay),
            size: 56,
            color: EColors.accentGlow,
          ),
          const SizedBox(width: ELayout.spaceLg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${current.temperature.round()}°',
                  style: EText.headline.large.copyWith(fontSize: 56),
                ),
                Text(current.condition.label, style: EText.body.medium),
                const SizedBox(height: ELayout.spaceXs),
                Text(
                  'H:${today.high.round()}°  L:${today.low.round()}°  ·  '
                  'Feels like ${current.apparentTemperature.round()}°',
                  style: EText.caption,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
