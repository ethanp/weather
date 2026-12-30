import 'package:ethan_ui/ethan_ui.dart';
import 'package:ethan_ui/testing.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:weather/model/city.dart';
import 'package:weather/model/city_forecast.dart';
import 'package:weather/providers/weather_providers.dart';
import 'package:weather/ui/chart_visibility_toggle.dart';
import 'package:weather/ui/pages/cities_page.dart';

import 'scenario_app.dart';

void main() {
  setUpAll(ETheme.loadAssetsForWidgetTests);

  Future<void> launchMacWindow(WidgetTester tester) => launchScenarioApp(
    tester,
    savedCities: scenarioCities,
    screen: EScreenFixture.macWindow(width: 1000, height: 1400),
  );

  /// A city's name appears in the chart's legend while its line is on the
  /// chart, and once more in its table row.
  int namesShownFor(City city) => find.text(city.name).evaluate().length;

  Finder rowOf(City city) => find.ancestor(
    of: find.byWidgetPredicate(
      (widget) =>
          widget is ChartVisibilityToggle && widget.cityName == city.name,
    ),
    matching: find.byType(EListRow),
  );

  /// The table's cities, top to bottom.
  List<City> citiesInRowOrder(WidgetTester tester) {
    final toggles = find
        .byType(ChartVisibilityToggle)
        .evaluate()
        .map((element) => element.widget as ChartVisibilityToggle)
        .toList();
    toggles.sort(
      (first, second) => tester
          .getTopLeft(find.byWidget(first))
          .dy
          .compareTo(tester.getTopLeft(find.byWidget(second)).dy),
    );
    return toggles
        .map(
          (toggle) =>
              scenarioCities.firstWhere((city) => city.name == toggle.cityName),
        )
        .toList();
  }

  Future<void> doubleTapRowOf(WidgetTester tester, City city) async {
    final Offset nameArea =
        tester.getTopLeft(rowOf(city)) + const Offset(24, 12);
    await tester.tapAt(nameArea);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tapAt(nameArea);
    await settleWithRealFileAccess(tester);
  }

  group('chart visibility', () {
    testWidgets('the toggle takes a city off the chart and puts it back', (
      tester,
    ) async {
      await launchMacWindow(tester);
      const phoenix = City(
        id: 5308655,
        name: 'Phoenix',
        region: 'Arizona',
        country: 'United States',
        latitude: 33.44838,
        longitude: -112.07404,
      );
      expect(namesShownFor(phoenix), 2);

      await tester.tap(find.byTooltip('Hide Phoenix from the chart'));
      await settleWithRealFileAccess(tester);
      expect(namesShownFor(phoenix), 1);
      expect(find.byTooltip('Show Phoenix on the chart'), findsOneWidget);

      await tester.tap(find.byTooltip('Show Phoenix on the chart'));
      await settleWithRealFileAccess(tester);
      expect(namesShownFor(phoenix), 2);
    });

    testWidgets('double tapping a row does the same, without opening it', (
      tester,
    ) async {
      await launchMacWindow(tester);
      final City boston = scenarioCities.last;

      await doubleTapRowOf(tester, boston);
      expect(namesShownFor(boston), 1);
      expect(find.byType(CitiesPage), findsOneWidget);
      expect(find.byTooltip('Show Boston on the chart'), findsOneWidget);

      await doubleTapRowOf(tester, boston);
      expect(namesShownFor(boston), 2);
    });

    testWidgets('a city can leave the chart whichever one is current', (
      tester,
    ) async {
      await launchMacWindow(tester);

      await tester.tap(find.byTooltip('Hide Chicago from the chart'));
      await settleWithRealFileAccess(tester);

      expect(namesShownFor(scenarioChicago), 1);
      expect(tester.takeException(), isNull);
    });

    testWidgets('with every city off, the chart says so', (tester) async {
      await launchMacWindow(tester);

      for (final city in scenarioCities) {
        await tester.tap(find.byTooltip('Hide ${city.name} from the chart'));
        await settleWithRealFileAccess(tester);
      }

      expect(find.text('No cities on the chart'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('sorting', () {
    double figureOf(
      WidgetTester tester,
      City city,
      double Function(CityTrend) of,
    ) {
      final container = ProviderScope.containerOf(
        tester.element(find.byType(CitiesPage)),
      );
      return of(container.read(cityFeelsLikeTrendProvider(city)).requireValue);
    }

    bool isOrdered(List<double> figures, {required bool descending}) {
      for (var index = 1; index < figures.length; index++) {
        final bool inOrder = descending
            ? figures[index - 1] >= figures[index]
            : figures[index - 1] <= figures[index];
        if (!inOrder) return false;
      }
      return true;
    }

    testWidgets('starts with the best 14-day score first', (tester) async {
      await launchMacWindow(tester);

      final scores = citiesInRowOrder(tester)
          .map(
            (city) => figureOf(
              tester,
              city,
              (trend) => trend.fortnightSummary.discomfortScore,
            ),
          )
          .toList();

      expect(isOrdered(scores, descending: false), isTrue);
    });

    testWidgets('a tap sorts by a column, highest first, and again reverses', (
      tester,
    ) async {
      await launchMacWindow(tester);
      double rainOf(City city) => figureOf(
        tester,
        city,
        (trend) => trend.fortnightSummary.totalPrecipitationInches,
      );

      await tester.tap(find.byTooltip('Sort by Rain'));
      await settleWithRealFileAccess(tester);
      final List<City> rainiestFirst = citiesInRowOrder(tester);
      expect(
        isOrdered(rainiestFirst.map(rainOf).toList(), descending: true),
        isTrue,
      );

      await tester.tap(find.byTooltip('Sort by Rain'));
      await settleWithRealFileAccess(tester);
      final List<City> driestFirst = citiesInRowOrder(tester);
      expect(
        isOrdered(driestFirst.map(rainOf).toList(), descending: false),
        isTrue,
      );
      expect(driestFirst, rainiestFirst.reversed.toList());
    });

    testWidgets('a score column starts with its lowest, which is its best', (
      tester,
    ) async {
      await launchMacWindow(tester);
      await tester.tap(find.byTooltip('Sort by Feels'));
      await settleWithRealFileAccess(tester);

      await tester.tap(find.byTooltip('Sort by 14d'));
      await settleWithRealFileAccess(tester);

      final scores = citiesInRowOrder(tester)
          .map(
            (city) => figureOf(
              tester,
              city,
              (trend) => trend.fortnightSummary.discomfortScore,
            ),
          )
          .toList();
      expect(isOrdered(scores, descending: false), isTrue);
    });
  });
}
