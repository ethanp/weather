import 'package:ethan_ui/ethan_ui.dart';
import 'package:ethan_ui/testing.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:weather/ui/pages/city_weather_page.dart';

import 'scenario_app.dart';

/// Writes the README screenshots from real Open-Meteo responses saved in
/// `test/readme_scenario/` (captured 2026-11-28), so the images do not change
/// when the weather does. Regenerate with:
///
///     flutter test --update-goldens test/readme_screenshot_generator_test.dart
/// A Mac window as the app is mostly used, drawn at the density the README
/// screenshots use.
EScreenFixture _macWindow(double height) => EScreenFixture.macWindow(
  width: macWindowWidth,
  height: height,
  pixelRatio: 1.5,
);

void main() {
  setUpAll(() async {
    await ETheme.loadAssetsForWidgetTests();
  });

  testWidgetsAtScreenshotMoment('portfolio ranked by weather score', (tester) async {
    await launchScenarioApp(
      tester,
      savedCities: scenarioCities,
      screen: _macWindow(960),
    );

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../screenshots/portfolio-ranked.png'),
    );
  });

  testWidgetsAtScreenshotMoment('hovering a row highlights its line on the chart', (
    tester,
  ) async {
    await launchScenarioApp(
      tester,
      savedCities: scenarioCities,
      screen: _macWindow(960),
    );

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    // The chart legend also says Seattle, above the table, so take the last.
    await mouse.moveTo(tester.getCenter(find.text('Seattle').last));
    await tester.pump();

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../screenshots/hover-highlight.png'),
    );
  });

  testWidgetsAtScreenshotMoment('first launch with no cities', (tester) async {
    await launchScenarioApp(
      tester,
      savedCities: const [],
      screen: _macWindow(560),
    );

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../screenshots/first-launch.png'),
    );
  });

  testWidgetsAtScreenshotMoment('adding a city by searching its name', (tester) async {
    await launchScenarioApp(
      tester,
      savedCities: scenarioCities.take(2).toList(),
      screen: _macWindow(780),
    );

    await tester.tap(find.byTooltip('Add city'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Portland');
    await tester.pump(const Duration(milliseconds: 400));
    await settleWithRealFileAccess(tester);

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../screenshots/add-city.png'),
    );
  });

  testWidgetsAtScreenshotMoment('a city forecast with current conditions', (tester) async {
    await launchScenarioApp(
      tester,
      savedCities: scenarioCities,
      screen: _macWindow(1240),
      home: const CityWeatherPage(city: scenarioChicago),
    );

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../screenshots/city-forecast.png'),
    );
  });

  testWidgetsAtScreenshotMoment('a city twenty-year temperature history', (tester) async {
    await launchScenarioApp(
      tester,
      savedCities: scenarioCities,
      screen: _macWindow(900),
      home: const CityWeatherPage(city: scenarioChicago),
    );
    await tester.drag(find.byType(ListView).first, const Offset(0, -4000));
    await settleWithRealFileAccess(tester);
    await tester.tap(find.widgetWithText(EFilterChip, '20Y'));
    await settleWithRealFileAccess(tester);

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../screenshots/city-history.png'),
    );
  });
}
