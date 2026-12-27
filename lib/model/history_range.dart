import 'package:ethan_ui/ethan_ui.dart';
import 'package:ethan_utils/ethan_utils.dart';

/// The stretches of past weather a city's history can be jumped to, each
/// ending on the latest archived day. The longest is all the history fetched.
enum HistoryRange({
  required final String chipLabel,
  required final int dayCount,
}) {
  oneMonth(chipLabel: '1M', dayCount: 30),
  threeMonths(chipLabel: '3M', dayCount: 91),
  oneYear(chipLabel: '1Y', dayCount: 365),
  fiveYears(chipLabel: '5Y', dayCount: 5 * 365),
  tenYears(chipLabel: '10Y', dayCount: 10 * 365),
  twentyYears(chipLabel: '20Y', dayCount: 20 * 365);

  /// The first day of this stretch when it ends on [lastDay].
  DateTime firstDayThrough(DateTime lastDay) =>
      lastDay.shiftedByDays(1 - dayCount);

  /// This stretch ending on [latest], cut short where history begins.
  EChartVisibleRange rangeThrough({
    required DateTime earliest,
    required DateTime latest,
  }) => EChartVisibleRange(
    start: firstDayThrough(latest),
    end: latest,
  ).clampedTo(earliest: earliest, latest: latest);
}
