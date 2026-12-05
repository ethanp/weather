import 'package:ethan_ui/ethan_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'scenario_app.dart';

/// Keeps the cities table fitting a phone. Regenerate after an intended
/// layout change with:
///
///     flutter test --update-goldens test/cities_table_phone_golden_test.dart
const _iphoneWidth = 393.0;
const _iphoneHeight = 1100.0;
const _phonePixelRatio = 3.0;

void main() {
  setUpAll(() async {
    await ETheme.loadFontsForWidgetTests();
  });

  testWidgets('cities table fits a phone', (tester) async {
    await launchScenarioApp(
      tester,
      savedCities: scenarioCities,
      windowHeight: _iphoneHeight,
      windowWidth: _iphoneWidth,
      pixelRatio: _phonePixelRatio,
    );

    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/cities_table_phone.png'),
    );
  });

  testWidgets('cities table scrolled to its score columns', (tester) async {
    await launchScenarioApp(
      tester,
      savedCities: scenarioCities,
      windowHeight: _iphoneHeight,
      windowWidth: _iphoneWidth,
      pixelRatio: _phonePixelRatio,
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
