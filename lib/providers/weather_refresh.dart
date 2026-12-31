import 'dart:async';

import 'package:clock/clock.dart';
import 'package:ethan_utils/ethan_utils.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../model/city.dart';
import 'weather_providers.dart';

const _logger = ELogger('WeatherRefresh');

final weatherRefreshProvider = Provider<WeatherRefresh>((ref) {
  final refresh = WeatherRefresh(ref);
  final lifecycle = AppLifecycleListener(onStateChange: refresh._onStateChange);
  refresh._schedule(WidgetsBinding.instance.lifecycleState);
  ref.onDispose(() {
    lifecycle.dispose();
    refresh._timer?.cancel();
  });
  return refresh;
});

class WeatherRefresh(final Ref _ref) {
  Timer? _timer;

  void _onStateChange(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(refresh());
      _timer?.cancel();
      _timer = null;
    }
    _schedule(state);
  }

  void _schedule(AppLifecycleState? state) {
    // An unfocused macOS window can still be visible.
    if (state == AppLifecycleState.resumed ||
        state == AppLifecycleState.inactive) {
      _timer ??= Timer.periodic(const Duration(minutes: 2), (_) => refresh());
      return;
    }
    _timer?.cancel();
    _timer = null;
  }

  /// Initial subscriptions fetch on launch. Later triggers refresh the same
  /// queries, including an open detail page, and join any pending requests.
  Future<void> refresh({City? historyCity}) async {
    if (_ref.read(todayProvider) != clock.now().startOfDay) {
      _ref.invalidate(todayProvider);
    }
    final active = [
      for (final family in [cityFeelsLikeTrendProvider, cityForecastProvider])
        for (final entry in _ref.container.allProviders(family: family))
          entry.provider as FutureProvider<Object>,
      if (historyCity != null &&
          _ref.read(cityHistoryProvider(historyCity).exists))
        cityHistoryProvider(historyCity),
    ];
    try {
      await Future.wait([
        for (final provider in active)
          if (_ref.read(provider).isLoading)
            _ref.read(provider.future)
          else
            _ref.refresh(provider.future),
      ]);
    } catch (error, stack) {
      // Each provider exposes its own error to the screen.
      _logger.warn('Could not refresh weather', error, stack);
    }
  }
}
