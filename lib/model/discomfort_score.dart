import 'comfort_period.dart';

/// A feels-like temperature at one hour on a city's own clock.
abstract interface class HourlyFeelsLike() {
  DateTime get time;
  double get feelsLikeTemperature;
}

class const ArchivedFeelsLike({
  @override required final DateTime time,
  @override required final double feelsLikeTemperature,
}) implements HourlyFeelsLike;

/// How uncomfortable a stretch of weather is; lower is better.
extension DiscomfortScoring on List<HourlyFeelsLike> {
  static const _slotMinutes = 10;

  /// Each 10-minute slot scores 1 point per degree its feels-like temperature
  /// is outside the [ComfortPeriod] zone for its time of day, and the slots
  /// are added up.
  ///
  /// Slots are the 10 minutes from each whole step between consecutive
  /// readings that start in [from] up to [until]. A slot's temperature is the
  /// straight line between its two readings, taken at the slot's midpoint,
  /// which is that line's average over the slot. Readings must be in time
  /// order; a gap between them is bridged by that same line.
  double discomfortScore({required DateTime from, required DateTime until}) {
    var score = 0.0;
    for (var index = 0; index + 1 < length; index++) {
      final HourlyFeelsLike before = this[index];
      final HourlyFeelsLike after = this[index + 1];
      final int gapMinutes = after.time.difference(before.time).inMinutes;
      for (
        var slotMinute = 0;
        slotMinute < gapMinutes;
        slotMinute += _slotMinutes
      ) {
        final DateTime slotStart = before.time.add(
          Duration(minutes: slotMinute),
        );
        if (slotStart.isBefore(from) || !slotStart.isBefore(until)) continue;
        final double fractionToAfter =
            (slotMinute + _slotMinutes / 2) / gapMinutes;
        final double slotTemperature =
            before.feelsLikeTemperature +
            (after.feelsLikeTemperature - before.feelsLikeTemperature) *
                fractionToAfter;
        score += ComfortPeriod.atHour(slotStart.hour)
            .degreesOutside(slotTemperature);
      }
    }
    return score;
  }
}
