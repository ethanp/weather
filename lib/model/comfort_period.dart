/// When a city's good-temperature zone applies, and what the zone is.
///
/// Zones are feels-like degrees on the city's own clock: 70-80° from 10am up
/// to 8pm, 55-70° in every other hour.
enum ComfortPeriod({required final double low, required final double high}) {
  daytime(low: 70, high: 80),
  overnight(low: 55, high: 70);

  static const daytimeFirstHour = 10;
  static const daytimeEndHour = 20;

  static ComfortPeriod atHour(int hourOfDay) =>
      hourOfDay >= daytimeFirstHour && hourOfDay < daytimeEndHour
      ? daytime
      : overnight;

  /// Whole and fractional degrees [temperature] is outside the zone, on
  /// whichever side it falls; 0 inside it, edges included.
  double degreesOutside(double temperature) {
    if (temperature < low) return low - temperature;
    if (temperature > high) return temperature - high;
    return 0;
  }
}
