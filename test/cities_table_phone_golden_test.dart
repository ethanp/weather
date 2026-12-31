import 'package:ethan_ui/ethan_ui.dart';
import 'package:ethan_ui/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'scenario_app.dart';

/// Keeps the cities table fitting Ethan's phone with Sugar Land as the only
/// saved city, as on the phone simulator it was tuned against. Regenerate
/// after an intended layout change with:
///
///     flutter test --update-goldens test/cities_table_phone_golden_test.dart
void main() {
  setUpAll(() async {
    await ETheme.loadAssetsForWidgetTests();
  });

  testWidgetsAtScreenshotMoment('cities table fits Ethan\'s iPhone', (tester) async {
    await launchScenarioApp(
      tester,
      savedCities: [scenarioSugarLand],
      capturedAtUtc: sugarLandCapturedAtUtc,
      screen: EScreenFixture.ethansIphone,
    );

    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/cities_table_phone.png'),
    );
  });

  testWidgetsAtScreenshotMoment('cities table scrolled to its last columns', (tester) async {
    await launchScenarioApp(
      tester,
      savedCities: [scenarioSugarLand],
      capturedAtUtc: sugarLandCapturedAtUtc,
      screen: EScreenFixture.ethansIphone,
    );

    await tester.drag(
      find.byType(SingleChildScrollView).last,
      const Offset(-2000, 0),
    );
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/cities_table_phone_scrolled.png'),
    );
  });
}
