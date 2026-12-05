import 'dart:convert';
import 'dart:io';

import 'package:ethan_ui/ethan_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:weather/app_identity.dart';
import 'package:weather/model/city.dart';
import 'package:weather/providers/weather_providers.dart';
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
  required double windowHeight,
  double windowWidth = macWindowWidth,
  double pixelRatio = 1.5,
  Widget home = const CitiesPage(),
}) async {
  debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
  addTearDown(() => debugDefaultTargetPlatformOverride = null);
  tester.view.devicePixelRatio = pixelRatio;
  tester.view.physicalSize = Size(windowWidth, windowHeight) * pixelRatio;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({
    'saved_cities': [for (final city in savedCities) jsonEncode(city.toJson())],
    'current_city_id': scenarioChicago.id,
  });

  await tester.pumpWidget(
    ProviderScope(
      overrides: [openMeteoClientProvider.overrideWithValue(_scenarioClient())],
      child: const EApp(
        displayName: AppIdentity.displayName,
        home: ScenarioHome(),
      ),
    ),
  );
  await settleIncludingBackdrop(tester);
  if (home is! CitiesPage) {
    Navigator.of(tester.element(find.byType(CitiesPage)))
        .push<void>(MaterialPageRoute<void>(builder: (_) => home));
    await settleIncludingBackdrop(tester);
  }
}

class const ScenarioHome() extends StatelessWidget {
  @override
  Widget build(BuildContext context) => const CitiesPage();
}

/// Lets fetches resolve, then gives the dithered backdrop gradients time to
/// finish. Each renders on a real isolate and decodes in the engine, and each
/// of those two steps needs real time to pass and then a pump to resume the
/// widget, so this alternates the two a few times.
Future<void> settleIncludingBackdrop(WidgetTester tester) async {
  await tester.pumpAndSettle();
  for (var round = 0; round < 3; round++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(seconds: 2)),
    );
    await tester.pumpAndSettle();
  }
}

OpenMeteoClient _scenarioClient() => OpenMeteoClient(
  httpClient: MockClient(_scenarioResponse),
  now: () => scenarioCapturedAtUtc,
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
          : _scenarioFile('historyscenarioChicago.json'),
      200,
    );
  }
  final String slug = _slugOf(url);
  final String kind = url.queryParameters.containsKey('past_days')
      ? 'trend'
      : 'forecast';
  return http.Response(_scenarioFile('${kind}_$slug.json'), 200);
}

/// The scenario city a request is for, as it is named in the fixture files.
String _slugOf(Uri url) => scenarioCities
    .firstWhere(
      (scenarioCity) =>
          '${scenarioCity.latitude}' == url.queryParameters['latitude'],
    )
    .name
    .toLowerCase()
    .replaceAll(' ', '_');

String _scenarioFile(String filename) =>
    File('test/readme_scenario/$filename').readAsStringSync();
