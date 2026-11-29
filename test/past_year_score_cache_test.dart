import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:weather/model/city.dart';
import 'package:weather/services/past_year_score_cache.dart';

const _chicago = City(
  id: 4887398,
  name: 'Chicago',
  region: 'Illinois',
  country: 'United States',
  latitude: 41.85,
  longitude: -87.65,
);

void main() {
  late PastYearScoreCache pastYearScoreCache;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    pastYearScoreCache = PastYearScoreCache(
      await SharedPreferences.getInstance(),
    );
  });

  test('a score is remembered for the day it was worked out', () async {
    expect(
      pastYearScoreCache.scoreComputedOn(_chicago, DateTime(2026, 11, 29)),
      isNull,
    );

    await pastYearScoreCache.save(_chicago, DateTime(2026, 11, 29), 123456.5);

    expect(
      pastYearScoreCache.scoreComputedOn(_chicago, DateTime(2026, 11, 29)),
      123456.5,
    );
  });

  test('a score from another day is not reused', () async {
    await pastYearScoreCache.save(_chicago, DateTime(2026, 11, 28), 100);

    expect(
      pastYearScoreCache.scoreComputedOn(_chicago, DateTime(2026, 11, 29)),
      isNull,
    );
  });
}
