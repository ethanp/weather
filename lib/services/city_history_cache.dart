import 'dart:convert';
import 'dart:io';

import 'package:ethan_utils/ethan_utils.dart';

import '../model/city.dart';
import '../model/city_forecast.dart';

/// Keeps each city's daily history in a file under [directory], because
/// Open-Meteo counts a 20-year request as hundreds of calls against its
/// per-minute limit, and past weather does not change.
class const CityHistoryCache(final Directory directory) {
  /// The archive revises its newest months, so these are always fetched again.
  static const _refetchedDayCount = 90;

  /// The days from [firstDay] through [lastDay], asking [fetchFrom] only for
  /// those not kept yet, then keeping the result. [fetchFrom] returns the days
  /// from the one it is given through [lastDay].
  Future<List<HistoricalDay>> historyOf(
    City city, {
    required DateTime firstDay,
    required DateTime lastDay,
    required Future<List<HistoricalDay>> Function(DateTime from) fetchFrom,
  }) async {
    final File historyFile = File('${directory.path}/history_${city.id}.json');
    final List<HistoricalDay> keptDays = _daysIn(historyFile);
    final DateTime refetchFrom = lastDay.shiftedByDays(1 - _refetchedDayCount);
    // A file that starts late or stops early would leave a hole.
    final bool keptDaysReachBack =
        keptDays.isNotEmpty &&
        !keptDays.first.date.isAfter(firstDay) &&
        !keptDays.last.date.isBefore(refetchFrom.shiftedByDays(-1));
    final DateTime from = keptDaysReachBack ? refetchFrom : firstDay;
    final List<HistoricalDay> history = [
      if (keptDaysReachBack)
        ...keptDays.where(
          (day) => !day.date.isBefore(firstDay) && day.date.isBefore(from),
        ),
      ...await fetchFrom(from),
    ];
    directory.createSync(recursive: true);
    historyFile.writeAsStringSync(
      jsonEncode([
        for (final day in history)
          [
            day.date.toIso8601String(),
            day.high,
            day.low,
            day.precipitationInches,
          ],
      ]),
    );
    return history;
  }

  List<HistoricalDay> _daysIn(File historyFile) {
    if (!historyFile.existsSync()) return const [];
    try {
      return [
        for (final dayJson
            in jsonDecode(historyFile.readAsStringSync()) as List)
          HistoricalDay(
            date: DateTime.parse((dayJson as List)[0] as String),
            high: (dayJson[1] as num).toDouble(),
            low: (dayJson[2] as num).toDouble(),
            precipitationInches: (dayJson[3] as num).toDouble(),
          ),
      ];
    } on FormatException {
      // A half-written file is fetched again in full.
      return const [];
    }
  }
}
