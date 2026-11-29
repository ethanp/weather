import 'dart:math' as math;

import 'package:ethan_ui/ethan_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../model/city_forecast.dart';

/// The 10-day forecast: each day's low-to-high span drawn against the coldest
/// low and warmest high of the whole window, so days compare at a glance.
class const DailyForecastList({required final List<DailyForecast> daily})
    extends StatelessWidget {
  static final DateFormat _weekdayFormat = DateFormat.E();

  @override
  Widget build(BuildContext context) {
    final double windowLow = daily.map((day) => day.low).reduce(math.min);
    final double windowHigh = daily.map((day) => day.high).reduce(math.max);
    return ECard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('10-day forecast', style: EText.cardTitle),
          const SizedBox(height: ELayout.spaceSm),
          for (var index = 0; index < daily.length; index++)
            _dayRow(daily[index], index, windowLow, windowHigh),
        ],
      ),
    );
  }

  Widget _dayRow(
    DailyForecast day,
    int index,
    double windowLow,
    double windowHigh,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: ELayout.spaceXs),
      child: Row(
        children: [
          SizedBox(
            width: 48,
            child: Text(
              index == 0 ? 'Today' : _weekdayFormat.format(day.date),
              style: EText.label.medium,
            ),
          ),
          Icon(
            day.condition.icon(isDay: true),
            size: 20,
            color: EColors.accentGlow,
          ),
          SizedBox(
            width: 40,
            child: Text(
              day.precipitationProbabilityPercent >= 10
                  ? '${day.precipitationProbabilityPercent}%'
                  : '',
              textAlign: TextAlign.center,
              style: EText.caption.copyWith(color: EColors.pending),
            ),
          ),
          SizedBox(
            width: 32,
            child: Text(
              '${day.low.round()}°',
              textAlign: TextAlign.right,
              style: EText.caption,
            ),
          ),
          const SizedBox(width: ELayout.spaceSm),
          Expanded(child: _temperatureSpan(day, windowLow, windowHigh)),
          const SizedBox(width: ELayout.spaceSm),
          SizedBox(
            width: 32,
            child: Text('${day.high.round()}°', style: EText.label.medium),
          ),
        ],
      ),
    );
  }

  Widget _temperatureSpan(
    DailyForecast day,
    double windowLow,
    double windowHigh,
  ) {
    final double windowRange = math.max(windowHigh - windowLow, 1);
    final double spanStart = (day.low - windowLow) / windowRange;
    final double spanEnd = (day.high - windowLow) / windowRange;
    return LayoutBuilder(
      builder: (context, constraints) => SizedBox(
        height: 5,
        child: Stack(
          children: [
            Container(
              decoration: BoxDecoration(
                color: EColors.surfaceInset,
                borderRadius: ELayout.borderRadiusPill,
              ),
            ),
            Positioned(
              left: spanStart * constraints.maxWidth,
              width: math.max((spanEnd - spanStart) * constraints.maxWidth, 5),
              top: 0,
              bottom: 0,
              child: Container(
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [EColors.accentGlow, EColors.warning],
                  ),
                  borderRadius: ELayout.borderRadiusPill,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
