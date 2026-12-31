import 'dart:async';
import 'dart:io';

import 'package:ethan_ui/ethan_ui.dart';
import 'package:ethan_ui/testing.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:weather/model/city_forecast.dart';
import 'package:weather/providers/weather_providers.dart';
import 'package:weather/providers/weather_refresh.dart';
import 'package:weather/services/open_meteo_client.dart';
import 'package:weather/ui/pages/cities_page.dart';
import 'package:weather/ui/pages/city_weather_page.dart';

import 'scenario_app.dart';

void main() {
  setUpAll(ETheme.loadAssetsForWidgetTests);

  testWidgets('refreshes on launch, every two active minutes, and on resume', (
    tester,
  ) async {
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await launchScenarioApp(
      tester,
      savedCities: [scenarioChicago],
      screen: EScreenFixture.ethansIphone,
    );
    final container = ProviderScope.containerOf(
      tester.element(find.byType(CitiesPage)),
    );
    final trend = cityFeelsLikeTrendProvider(scenarioChicago);
    final CityTrend initial = container.read(trend).requireValue;
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    final int initialUpdate = prefs.getInt('weather_last_updated_at')!;

    await tester.pump(const Duration(seconds: 119));
    expect(container.read(trend).requireValue, same(initial));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    final CityTrend periodic = container.read(trend).requireValue;
    expect(periodic, isNot(same(initial)));
    expect(prefs.getInt('weather_last_updated_at'), greaterThan(initialUpdate));

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump(const Duration(minutes: 2));
    await tester.pump();
    final CityTrend unfocused = container.read(trend).requireValue;
    expect(unfocused, isNot(same(periodic)));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump(const Duration(minutes: 4));
    expect(container.read(trend).requireValue, same(unfocused));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    final CityTrend resumed = container.read(trend).requireValue;
    expect(resumed, isNot(same(unfocused)));
    await tester.pump(const Duration(minutes: 2));
    await tester.pump();
    expect(container.read(trend).requireValue, isNot(same(resumed)));
  }, tags: 'smoke');

  for (final bool detail in [false, true]) {
    testWidgets(
      'pull refreshes the ${detail ? 'city forecast' : 'portfolio'}',
      (tester) async {
        await launchScenarioApp(
          tester,
          savedCities: [scenarioChicago],
          screen: EScreenFixture.ethansIphone,
          home: detail
              ? const CityWeatherPage(city: scenarioChicago)
              : const CitiesPage(),
        );
        final container = ProviderScope.containerOf(
          tester.element(find.byType(EPullToRefresh)),
        );
        final provider = detail
            ? cityForecastProvider(scenarioChicago)
            : cityFeelsLikeTrendProvider(scenarioChicago);
        final Object before = container.read(provider).requireValue;
        final Rect list = tester.getRect(find.byType(ListView).first);
        await tester.dragFrom(
          list.topLeft + const Offset(12, 20),
          Offset(0, list.height * 0.8),
        );
        await tester.pumpAndSettle();
        expect(container.read(provider).requireValue, isNot(same(before)));
      },
    );
  }

  testWidgets(
    'a failed cold start retains the saved time and concurrent retries share a request',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'weather_last_updated_at': 12345,
      });
      var attempts = 0;
      final reply = Completer<http.Response>();
      final client = OpenMeteoClient(
        httpClient: MockClient((_) async {
          if (++attempts == 1)
            return http.Response('{"reason":"Offline"}', 503);
          return reply.future;
        }),
      );
      final container = ProviderContainer.test(
        retry: (_, _) => null,
        overrides: [openMeteoClientProvider.overrideWithValue(client)],
      );
      final provider = cityForecastProvider(scenarioChicago);
      container.listen(provider, (_, _) {});
      await expectLater(
        container.read(provider.future),
        throwsA(isA<OpenMeteoException>()),
      );
      final prefs = await SharedPreferences.getInstance();
      await prefs.reload();
      expect(prefs.getInt('weather_last_updated_at'), 12345);
      final refresh = container.read(weatherRefreshProvider);
      final first = refresh.refresh();
      final second = refresh.refresh();
      reply.complete(
        http.Response(
          File('test/fixtures/chicago_forecast.json').readAsStringSync(),
          200,
        ),
      );
      await Future.wait([first, second]);
      expect(attempts, 2);
      await prefs.reload();
      expect(prefs.getInt('weather_last_updated_at'), greaterThan(12345));
      container.dispose();
      await tester.pump();
    },
  );
}
