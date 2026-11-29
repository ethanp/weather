import 'dart:convert';
import 'dart:io';

import 'package:ethan_ui/ethan_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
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
import 'package:weather/ui/pages/city_weather_page.dart';

/// Writes the README screenshots from real Open-Meteo responses saved in
/// `test/readme_scenario/` (captured 2026-11-28), so the images do not change
/// when the weather does. Regenerate with:
///
///     flutter test --update-goldens test/readme_screenshot_generator_test.dart
const _pixelRatio = 1.5;

/// A Mac window, as the app is mostly used.
const _macWindowWidth = 1000.0;

/// The moment the scenario was captured, which is "now" for every city.
final DateTime _capturedAtUtc = DateTime.utc(2026, 11, 29, 4, 40);

const _chicago = City(
  id: 4887398,
  name: 'Chicago',
  region: 'Illinois',
  country: 'United States',
  latitude: 41.85003,
  longitude: -87.65005,
);

const _scenarioCities = [
  _chicago,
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

void main() {
  setUpAll(() async {
    await ETheme.loadFontsForWidgetTests();
  });

  testWidgets('portfolio ranked by weather score', (tester) async {
    await _launchApp(tester, savedCities: _scenarioCities, windowHeight: 960);

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../screenshots/portfolio-ranked.png'),
    );
  });

  testWidgets('hovering a row highlights its line on the chart', (
    tester,
  ) async {
    await _launchApp(tester, savedCities: _scenarioCities, windowHeight: 960);

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(
      tester.getCenter(
        find.descendant(
          of: find.byType(EListRow),
          matching: find.text('Seattle'),
        ),
      ),
    );
    await tester.pump();

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../screenshots/hover-highlight.png'),
    );
  });

  testWidgets('first launch with no cities', (tester) async {
    await _launchApp(tester, savedCities: const [], windowHeight: 560);

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../screenshots/first-launch.png'),
    );
  });

  testWidgets('adding a city by searching its name', (tester) async {
    await _launchApp(
      tester,
      savedCities: _scenarioCities.take(2).toList(),
      windowHeight: 780,
    );

    await tester.tap(find.byTooltip('Add city'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Portland');
    await tester.pump(const Duration(milliseconds: 400));
    await _settleIncludingBackdrop(tester);

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../screenshots/add-city.png'),
    );
  });

  testWidgets('a city forecast with current conditions', (tester) async {
    await _launchApp(
      tester,
      savedCities: _scenarioCities,
      windowHeight: 1240,
      home: const CityWeatherPage(city: _chicago),
    );

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../screenshots/city-forecast.png'),
    );
  });

  testWidgets('a city five-year temperature history', (tester) async {
    await _launchApp(
      tester,
      savedCities: _scenarioCities,
      windowHeight: 900,
      home: const CityWeatherPage(city: _chicago),
    );
    await tester.drag(find.byType(ListView).first, const Offset(0, -4000));
    await _settleIncludingBackdrop(tester);
    await tester.tap(find.widgetWithText(EFilterChip, '5Y'));
    await _settleIncludingBackdrop(tester);

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../screenshots/city-history.png'),
    );
  });
}

Future<void> _launchApp(
  WidgetTester tester, {
  required List<City> savedCities,
  required double windowHeight,
  Widget home = const CitiesPage(),
}) async {
  debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
  addTearDown(() => debugDefaultTargetPlatformOverride = null);
  tester.view.devicePixelRatio = _pixelRatio;
  tester.view.physicalSize = Size(_macWindowWidth, windowHeight) * _pixelRatio;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({
    'saved_cities': [for (final city in savedCities) jsonEncode(city.toJson())],
    'current_city_id': _chicago.id,
  });

  await tester.pumpWidget(
    ProviderScope(
      overrides: [openMeteoClientProvider.overrideWithValue(_scenarioClient())],
      child: const EApp(displayName: AppIdentity.displayName, home: _Home()),
    ),
  );
  await _settleIncludingBackdrop(tester);
  if (home is! CitiesPage) {
    Navigator.of(tester.element(find.byType(CitiesPage)))
        .push<void>(MaterialPageRoute<void>(builder: (_) => home));
    await _settleIncludingBackdrop(tester);
  }
}

class const _Home() extends StatelessWidget {
  @override
  Widget build(BuildContext context) => const CitiesPage();
}

/// Lets fetches resolve, then gives the dithered backdrop gradients time to
/// finish. Each renders on a real isolate and decodes in the engine, and each
/// of those two steps needs real time to pass and then a pump to resume the
/// widget, so this alternates the two a few times.
Future<void> _settleIncludingBackdrop(WidgetTester tester) async {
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
  now: () => _capturedAtUtc,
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
          : _scenarioFile('history_chicago.json'),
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
String _slugOf(Uri url) => _scenarioCities
    .firstWhere(
      (scenarioCity) =>
          '${scenarioCity.latitude}' == url.queryParameters['latitude'],
    )
    .name
    .toLowerCase()
    .replaceAll(' ', '_');

String _scenarioFile(String filename) =>
    File('test/readme_scenario/$filename').readAsStringSync();
