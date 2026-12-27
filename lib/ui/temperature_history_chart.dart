import 'dart:math' as math;

import 'package:ethan_ui/ethan_ui.dart';
import 'package:ethan_utils/ethan_utils.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../model/city.dart';
import '../model/city_forecast.dart';
import '../model/history_range.dart';
import '../providers/weather_providers.dart';

/// Daily highs and lows over a stretch of the past 20 years, picked with a
/// [HistoryRange] chip or by dragging the range scrubber under the chips.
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

  HistoryRange _presetRange = HistoryRange.oneYear;

  /// What the scrubber was dragged to; null while a chip's range shows.
  EChartVisibleRange? _scrubbedRange;
  EChartSelectedPoint<DateTime>? _selectedPoint;

  @override
  Widget build(BuildContext context) {
    return ECard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('History', style: EText.cardTitle),
          ELayout.vSpace.sm,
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
    final DateTime earliest = allDays.first.date;
    final DateTime latest = allDays.last.date;
    final EChartVisibleRange visible =
        _scrubbedRange?.clampedTo(earliest: earliest, latest: latest) ??
        _presetRange.rangeThrough(earliest: earliest, latest: latest);
    final List<HistoricalDay> visibleDays = allDays
        .where(
          (day) =>
              !day.date.isBefore(visible.start) &&
              !day.date.isAfter(visible.end),
        )
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _rangeSummary(visibleDays),
        ELayout.vSpace.sm,
        _temperatureChart(visibleDays, visible),
        ELayout.vSpace.sm,
        _rangeChips(allDays, visible),
        ELayout.vSpace.xs,
        _rangeScrubber(allDays, visible),
      ],
    );
  }

  Widget _temperatureChart(
    List<HistoricalDay> visibleDays,
    EChartVisibleRange visible,
  ) {
    return SizedBox(
      height: _chartHeight,
      child: Stack(
        children: [
          EChart<DateTime>(
            series: [
              _temperatureLine(_highSeriesId, visibleDays, EColors.warning),
              _temperatureLine(_lowSeriesId, visibleDays, EColors.accentGlow),
            ],
            valueScale: _temperatureScale(visibleDays),
            start: visible.start,
            end: visible.end,
            leftPadding: 40,
            selectedPoint: _selectedPoint,
            onPointSelected: (point) => setState(() => _selectedPoint = point),
          ),
          if (_selectedPoint != null) _selectedDayCaption(visibleDays),
        ],
      ),
    );
  }

  Widget _rangeChips(List<HistoricalDay> allDays, EChartVisibleRange visible) {
    return Wrap(
      spacing: ELayout.spaceXs,
      runSpacing: ELayout.spaceXs,
      children: [
        for (final range in HistoryRange.values)
          EFilterChip(
            label: range.chipLabel,
            color: EColors.accentGlow,
            compact: true,
            selected:
                range.rangeThrough(
                  earliest: allDays.first.date,
                  latest: allDays.last.date,
                ) ==
                visible,
            onActivated: () => setState(() {
              _presetRange = range;
              _scrubbedRange = null;
              _selectedPoint = null;
            }),
          ),
      ],
    );
  }

  Widget _rangeScrubber(
    List<HistoricalDay> allDays,
    EChartVisibleRange visible,
  ) {
    return EChartAllTimeRangeScrubber(
      rangeStart: allDays.first.date,
      rangeEnd: allDays.last.date,
      samples: _highsAboveColdest(allDays),
      lineColor: EColors.warning,
      dateSpacing: EChartScrubberDateSpacing.magnifiedAroundVisibleRange,
      visible: visible,
      onVisibleRangeChanged: (range) => setState(() {
        _scrubbedRange = range;
        _selectedPoint = null;
      }),
    );
  }

  /// The daily highs the scrubber draws, measured up from the coldest one, so
  /// the swing of the seasons uses its whole height and below-zero highs stay
  /// on it.
  List<EChartAllTimeRangeSample> _highsAboveColdest(
    List<HistoricalDay> allDays,
  ) {
    final double coldestHigh = allDays.map((day) => day.high).reduce(math.min);
    return [
      for (final day in allDays)
        EChartAllTimeRangeSample(date: day.date, value: day.high - coldestHigh),
    ];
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
            borderRadius: ELayout.borderRadiusSm,
            border: Border.all(color: EColors.border),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Text(
              '${_dayFormat.format(day.date)} · H ${day.high.round()}° · '
              'L ${day.low.round()}° · '
              '${day.precipitationInches.toStringAsFixed(2)} in',
              style: EText.caption.inChartFont,
            ),
          ),
        ),
      ),
    );
  }
}
