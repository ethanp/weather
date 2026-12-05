import 'package:ethan_ui/ethan_ui.dart';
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
void main() {
  setUpAll(() async {
    await ETheme.loadFontsForWidgetTests();
  });

  testWidgets('portfolio ranked by weather score', (tester) async {
    await launchScenarioApp(
      tester,
      savedCities: scenarioCities,
      windowHeight: 960,
    );

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../screenshots/portfolio-ranked.png'),
    );
  });

  testWidgets('hovering a row highlights its line on the chart', (
    tester,
  ) async {
    await launchScenarioApp(
      tester,
      savedCities: scenarioCities,
      windowHeight: 960,
    );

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
    await launchScenarioApp(tester, savedCities: const [], windowHeight: 560);

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../screenshots/first-launch.png'),
    );
  });

  testWidgets('adding a city by searching its name', (tester) async {
    await launchScenarioApp(
      tester,
      savedCities: scenarioCities.take(2).toList(),
      windowHeight: 780,
    );

    await tester.tap(find.byTooltip('Add city'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Portland');
    await tester.pump(const Duration(milliseconds: 400));
    await settleIncludingBackdrop(tester);

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../screenshots/add-city.png'),
    );
  });

  testWidgets('a city forecast with current conditions', (tester) async {
    await launchScenarioApp(
      tester,
      savedCities: scenarioCities,
      windowHeight: 1240,
      home: const CityWeatherPage(city: scenarioChicago),
    );

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../screenshots/city-forecast.png'),
    );
  });

  testWidgets('a city five-year temperature history', (tester) async {
    await launchScenarioApp(
      tester,
      savedCities: scenarioCities,
      windowHeight: 900,
      home: const CityWeatherPage(city: scenarioChicago),
    );
    await tester.drag(find.byType(ListView).first, const Offset(0, -4000));
    await settleIncludingBackdrop(tester);
    await tester.tap(find.widgetWithText(EFilterChip, '5Y'));
    await settleIncludingBackdrop(tester);

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../screenshots/city-history.png'),
    );
  });
}
