import 'dart:io';

import 'package:ethan_utils/ethan_utils.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:weather/model/city_forecast.dart';
import 'package:weather/services/city_history_cache.dart';

import 'scenario_app.dart';

void main() {
  late Directory historyDirectory;
  late CityHistoryCache historyCache;
  final List<DateTime> requestedFrom = [];

  setUp(() {
    historyDirectory = Directory.systemTemp.createTempSync('weather_history');
    historyCache = CityHistoryCache(historyDirectory);
    requestedFrom.clear();
  });
  tearDown(() => historyDirectory.deleteSync(recursive: true));

  Future<List<HistoricalDay>> historyBetween(
    DateTime firstDay,
    DateTime lastDay,
  ) => historyCache.historyOf(
    scenarioChicago,
    firstDay: firstDay,
    lastDay: lastDay,
    fetchFrom: (from) async {
      requestedFrom.add(from);
      return [
        for (
          var date = from;
          !date.isAfter(lastDay);
          date = date.shiftedByDays(1)
        )
          HistoricalDay(date: date, high: 50, low: 40, precipitationInches: 0.1),
      ];
    },
  );

  void expectEveryDayOnce(
    List<HistoricalDay> history,
    DateTime firstDay,
    DateTime lastDay,
  ) {
    expect(history.map((day) => day.date), [
      for (
        var date = firstDay;
        !date.isAfter(lastDay);
        date = date.shiftedByDays(1)
      )
        date,
    ]);
  }

  test('a later day asks only for the newest months', () async {
    await historyBetween(DateTime(2007), DateTime(2026, 12, 1));
    final history = await historyBetween(
      DateTime(2007, 1, 2),
      DateTime(2026, 12, 2),
    );

    expect(requestedFrom, [DateTime(2007), DateTime(2026, 9, 4)]);
    expectEveryDayOnce(history, DateTime(2007, 1, 2), DateTime(2026, 12, 2));
  });

  test('history not opened for months is fetched whole', () async {
    await historyBetween(DateTime(2007), DateTime(2026, 1, 1));
    final history = await historyBetween(
      DateTime(2007, 12),
      DateTime(2026, 12, 1),
    );

    expect(requestedFrom.last, DateTime(2007, 12));
    expectEveryDayOnce(history, DateTime(2007, 12), DateTime(2026, 12, 1));
  });

  test('a half-written file is fetched again', () async {
    File(
      '${historyDirectory.path}/history_${scenarioChicago.id}.json',
    ).writeAsStringSync('[["2026-01-0');

    final history = await historyBetween(DateTime(2026), DateTime(2026, 2));

    expectEveryDayOnce(history, DateTime(2026), DateTime(2026, 2));
  });
}
