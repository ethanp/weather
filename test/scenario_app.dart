import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ethan_ui/ethan_ui.dart';
import 'package:ethan_ui/testing.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:weather/model/city.dart';
import 'package:weather/model/saved_cities.dart';
import 'package:weather/providers/weather_providers.dart';
import 'package:weather/services/city_history_cache.dart';
import 'package:weather/services/open_meteo_client.dart';
import 'package:weather/ui/pages/cities_page.dart';

/// A Mac window, as the app is mostly used.
const macWindowWidth = 1000.0;

/// The moment the scenario was captured, which is "now" for every city.
final DateTime scenarioCapturedAtUtc = DateTime.utc(2026, 11, 29, 4, 40);

const scenarioChicago = City(
  id: 4887398,
  name: 'Chicago',
  region: 'Illinois',
  country: 'United States',
  latitude: 41.85003,
  longitude: -87.65005,
);

/// Captured 2026-12-05; the only saved city in the phone simulator the phone
/// golden tests are compared against.
const scenarioSugarLand = City(
  id: 4734825,
  name: 'Sugar Land',
  region: 'Texas',
  country: 'United States',
  latitude: 29.61968,
  longitude: -95.63495,
);

final DateTime sugarLandCapturedAtUtc = DateTime.utc(2026, 12, 5, 19, 53);

const scenarioCities = [
  scenarioChicago,
  City(
    id: 5391811,
    name: 'San Diego',
    region: 'California',
    country: 'United States',
    latitude: 32.71571,
    longitude: -117.16472,
  ),
  City(
    id: 5809844,
    name: 'Seattle',
    region: 'Washington',
    country: 'United States',
    latitude: 47.60621,
    longitude: -122.33207,
  ),
  City(
    id: 5308655,
    name: 'Phoenix',
    region: 'Arizona',
    country: 'United States',
    latitude: 33.44838,
    longitude: -112.07404,
  ),
  City(
    id: 4930956,
    name: 'Boston',
    region: 'Massachusetts',
    country: 'United States',
    latitude: 42.35843,
    longitude: -71.05977,
  ),
];

Future<void> launchScenarioApp(
  WidgetTester tester, {
  required List<City> savedCities,
  required EScreenFixture screen,
  DateTime? capturedAtUtc,
  Widget home = const CitiesPage(),
}) async {
  final DateTime capturedAt = capturedAtUtc ?? scenarioCapturedAtUtc;
  screen.apply(tester);
  final Directory historyDirectory = Directory.systemTemp.createTempSync(
    'weather_history',
  );
  addTearDown(() => historyDirectory.deleteSync(recursive: true));
  SharedPreferences.setMockInitialValues({});

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        cityHistoryCacheProvider.overrideWith(
          (ref) => CityHistoryCache(historyDirectory),
        ),
        openMeteoClientProvider.overrideWithValue(_scenarioClient(capturedAt)),
        todayProvider.overrideWithValue(
          DateTime(capturedAt.year, capturedAt.month, capturedAt.day),
        ),
        savedCitiesProvider.overrideWith(
          () => _ScenarioSavedCitiesNotifier(savedCities),
        ),
      ],
      child: const EApp(displayName: 'Weather', home: ScenarioHome()),
    ),
  );
  await settleWithRealFileAccess(tester);
  if (home is! CitiesPage) {
    Navigator.of(tester.element(find.byType(CitiesPage)))
        .push<void>(MaterialPageRoute<void>(builder: (_) => home));
    await settleWithRealFileAccess(tester);
  }
}

/// The portfolio as the scenario saved it, with Chicago current, standing in
/// for the synced database. Switching a city off the chart or back on is
/// kept, as the database would keep it.
class _ScenarioSavedCitiesNotifier(final List<City> _savedCities)
    extends SavedCitiesNotifier {
  final Set<City> _citiesHiddenFromChart = {};
  final StreamController<SavedCities> _changes =
      StreamController<SavedCities>();

  @override
  Stream<SavedCities> build() async* {
    ref.onDispose(_changes.close);
    yield _savedCitiesNow();
    yield* _changes.stream;
  }

  @override
  Future<void> setHiddenFromChart(City city, {required bool isHidden}) async {
    if (isHidden) {
      _citiesHiddenFromChart.add(city);
    } else {
      _citiesHiddenFromChart.remove(city);
    }
    _changes.add(_savedCitiesNow());
  }

  SavedCities _savedCitiesNow() => SavedCities(
    cities: _savedCities,
    currentCityId: scenarioChicago.id,
    citiesHiddenFromChart: {..._citiesHiddenFromChart},
  );
}

class const ScenarioHome() extends StatelessWidget {
  @override
  Widget build(BuildContext context) => const CitiesPage();
}

/// Lets fetches and the history cache's file reads and writes finish. They
/// take real time, which a widget test's clock does not pass, and each may
/// start the next, so this alternates real time and frames. Three rounds: each
/// settle moves the fake clock, which the refresh timer also runs on.
Future<void> settleWithRealFileAccess(WidgetTester tester) async {
  await tester.pumpAndSettle();
  for (var round = 0; round < 3; round++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 150)),
    );
    await tester.pumpAndSettle();
  }
}

OpenMeteoClient _scenarioClient(DateTime capturedAtUtc) => OpenMeteoClient(
  httpClient: MockClient(_scenarioResponse),
  now: () => capturedAtUtc,
);

Future<http.Response> _scenarioResponse(http.Request request) async {
  final Uri url = request.url;
  if (url.host == 'geocoding-api.open-meteo.com') {
    return http.Response(_scenarioFile('search_portland.json'), 200);
  }
  if (url.host == 'archive-api.open-meteo.com') {
    return http.Response(
      url.queryParameters.containsKey('hourly')
          ? _scenarioFile('year_feels_like_${_slugOf(url)}.json')
          : _scenarioHistory(url),
      200,
    );
  }
  final String slug = _slugOf(url);
  final String kind = url.queryParameters.containsKey('past_days')
      ? 'trend'
      : 'forecast';
  return http.Response(_scenarioFile('${kind}_$slug.json'), 200);
}

/// Only the requested days of the saved history, as the archive answers.
String _scenarioHistory(Uri url) {
  final historyJson =
      jsonDecode(_scenarioFile('history_chicago.json')) as Map<String, dynamic>;
  final dailyJson = historyJson['daily'] as Map<String, dynamic>;
  final dates = (dailyJson['time'] as List).cast<String>();
  final String firstDate = url.queryParameters['start_date']!;
  final String lastDate = url.queryParameters['end_date']!;
  final requested = [
    for (var index = 0; index < dates.length; index++)
      if (dates[index].compareTo(firstDate) >= 0 &&
          dates[index].compareTo(lastDate) <= 0)
        index,
  ];
  return jsonEncode({
    'daily': {
      for (final series in dailyJson.entries)
        series.key: [
          for (final index in requested) (series.value as List)[index],
        ],
    },
  });
}

/// The scenario city a request is for, as it is named in the fixture files.
String _slugOf(Uri url) => [...scenarioCities, scenarioSugarLand]
    .firstWhere(
      (scenarioCity) =>
          '${scenarioCity.latitude}' == url.queryParameters['latitude'],
    )
    .name
    .toLowerCase()
    .replaceAll(' ', '_');

String _scenarioFile(String filename) =>
    File('test/readme_scenario/$filename').readAsStringSync();
