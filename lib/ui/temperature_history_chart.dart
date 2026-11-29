import 'dart:math' as math;

import 'package:ethan_ui/ethan_ui.dart';
import 'package:ethan_utils/ethan_utils.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../model/city.dart';
import '../model/city_forecast.dart';
import '../providers/weather_providers.dart';

enum HistoryRange({
  required final String chipLabel,
  required final int dayCount,
}) {
  oneMonth(chipLabel: '1M', dayCount: 30),
  threeMonths(chipLabel: '3M', dayCount: 91),
  oneYear(chipLabel: '1Y', dayCount: 365),
  fiveYears(chipLabel: '5Y', dayCount: 5 * 365),
}

/// Daily highs and lows over a chosen stretch of the past 5 years.
class const TemperatureHistoryChart({required final City city})
    extends ConsumerStatefulWidget {
  @override
  ConsumerState<TemperatureHistoryChart> createState() =>
      _TemperatureHistoryChartState();
}

class _TemperatureHistoryChartState()
    extends ConsumerState<TemperatureHistoryChart> {
  static final DateFormat _dayFormat = DateFormat.yMMMd();
  static const _highSeriesId = 'high';
  static const _lowSeriesId = 'low';
  static const _chartHeight = 220.0;

  HistoryRange _range = HistoryRange.oneYear;
  EChartSelectedPoint<DateTime>? _selectedPoint;

  @override
  Widget build(BuildContext context) {
    return ECard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('History', style: EText.cardTitle),
          const SizedBox(height: ELayout.spaceSm),
          ref
              .watch(cityHistoryProvider(widget.city))
              .when(
                loading: () => const SizedBox(
                  height: _chartHeight,
                  child: ELoadingState(message: 'Loading history …'),
                ),
                error: (error, _) => SizedBox(
                  height: _chartHeight,
                  child: EEmptyState(
                    title: 'Could not load history',
                    message: '$error',
                    icon: Icons.cloud_off,
                  ),
                ),
                data: _historyBody,
              ),
        ],
      ),
    );
  }

  Widget _historyBody(List<HistoricalDay> allDays) {
    final DateTime lastDay = allDays.last.date;
    final DateTime firstVisibleDay = lastDay.shiftedByDays(1 - _range.dayCount);
    final visibleDays = allDays
        .where((day) => !day.date.isBefore(firstVisibleDay))
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _rangeSummary(visibleDays),
        const SizedBox(height: ELayout.spaceSm),
        SizedBox(
          height: _chartHeight,
          child: Stack(
            children: [
              EChart<DateTime>(
                series: [
                  _temperatureLine(_highSeriesId, visibleDays, EColors.warning),
                  _temperatureLine(
                    _lowSeriesId,
                    visibleDays,
                    EColors.accentGlow,
                  ),
                ],
                valueScale: _temperatureScale(visibleDays),
                start: firstVisibleDay,
                end: lastDay,
                leftPadding: 40,
                selectedPoint: _selectedPoint,
                onPointSelected: (point) =>
                    setState(() => _selectedPoint = point),
              ),
              if (_selectedPoint != null) _selectedDayCaption(visibleDays),
            ],
          ),
        ),
        const SizedBox(height: ELayout.spaceSm),
        Wrap(
          spacing: ELayout.spaceXs,
          children: [
            for (final range in HistoryRange.values)
              EFilterChip(
                label: range.chipLabel,
                color: EColors.accentGlow,
                compact: true,
                selected: range == _range,
                onActivated: () => setState(() {
                  _range = range;
                  _selectedPoint = null;
                }),
              ),
          ],
        ),
      ],
    );
  }

  Widget _rangeSummary(List<HistoricalDay> visibleDays) {
    final double averageHigh = visibleDays.avgBy((day) => day.high);
    final double averageLow = visibleDays.avgBy((day) => day.low);
    final double totalPrecipitation = visibleDays.sumBy(
      (day) => day.precipitationInches,
    );
    return EChartLegend(
      entries: [
        _legendEntry('Avg high', '${averageHigh.round()}°', EColors.warning),
        _legendEntry('Avg low', '${averageLow.round()}°', EColors.accentGlow),
        _legendEntry(
          'Precipitation',
          '${totalPrecipitation.toStringAsFixed(1)} in',
          EColors.pending,
        ),
      ],
    );
  }

  EChartLegendEntry _legendEntry(String label, String value, Color color) {
    return EChartLegendEntry(
      swatch: Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
      label: label,
      value: value,
      labelStyle: EText.caption.copyWith(color: color),
      valueStyle: EText.caption.copyWith(
        color: color,
        fontWeight: FontWeight.w600,
      ),
    );
  }

  EChartSeries<DateTime> _temperatureLine(
    String seriesId,
    List<HistoricalDay> visibleDays,
    Color color,
  ) {
    return EChartSeries.line(
      id: seriesId,
      color: color,
      points: [
        for (final day in visibleDays)
          EChartPoint<DateTime>(
            date: day.date,
            value: seriesId == _highSeriesId ? day.high : day.low,
            id: day.date,
          ),
      ],
    );
  }

  /// Gridlines every 10°, or every 20° when the span is wide.
  EChartValueScale _temperatureScale(List<HistoricalDay> visibleDays) {
    final double coldest = visibleDays.map((day) => day.low).reduce(math.min);
    final double warmest = visibleDays.map((day) => day.high).reduce(math.max);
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

  Widget _selectedDayCaption(List<HistoricalDay> visibleDays) {
    final EChartSelectedPoint<DateTime> selected = _selectedPoint!;
    final HistoricalDay day = visibleDays.firstWhere(
      (visibleDay) => visibleDay.date == selected.pointId,
    );
    return Align(
      alignment: Alignment.topCenter,
      child: Padding(
        padding: const EdgeInsets.only(top: 4),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: EColors.backgroundLift.withValues(alpha: 0.92),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: EColors.border),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Text(
              '${_dayFormat.format(day.date)} · H ${day.high.round()}° · '
              'L ${day.low.round()}° · '
              '${day.precipitationInches.toStringAsFixed(2)} in',
              style: EText.caption,
            ),
          ),
        ),
      ),
    );
  }
}
