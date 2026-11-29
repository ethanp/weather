import 'package:material_ui/material_ui.dart';

/// What the sky is doing, grouped from the WMO weather codes Open-Meteo returns.
enum WeatherCondition({
  required final String label,
  required final IconData dayIcon,
  required final IconData nightIcon,
}) {
  clear(
    label: 'Clear',
    dayIcon: Icons.wb_sunny_outlined,
    nightIcon: Icons.nightlight_outlined,
  ),
  partlyCloudy(
    label: 'Partly cloudy',
    dayIcon: Icons.wb_cloudy_outlined,
    nightIcon: Icons.nights_stay_outlined,
  ),
  cloudy(
    label: 'Cloudy',
    dayIcon: Icons.cloud_outlined,
    nightIcon: Icons.cloud_outlined,
  ),
  fog(label: 'Fog', dayIcon: Icons.foggy, nightIcon: Icons.foggy),
  drizzle(label: 'Drizzle', dayIcon: Icons.grain, nightIcon: Icons.grain),
  rain(
    label: 'Rain',
    dayIcon: Icons.water_drop_outlined,
    nightIcon: Icons.water_drop_outlined,
  ),
  snow(label: 'Snow', dayIcon: Icons.ac_unit, nightIcon: Icons.ac_unit),
  thunderstorm(
    label: 'Thunderstorm',
    dayIcon: Icons.thunderstorm_outlined,
    nightIcon: Icons.thunderstorm_outlined,
  );

  static WeatherCondition fromWmoCode(int wmoCode) => switch (wmoCode) {
    0 || 1 => clear,
    2 => partlyCloudy,
    3 => cloudy,
    45 || 48 => fog,
    51 || 53 || 55 || 56 || 57 => drizzle,
    61 || 63 || 65 || 66 || 67 || 80 || 81 || 82 => rain,
    71 || 73 || 75 || 77 || 85 || 86 => snow,
    95 || 96 || 99 => thunderstorm,
    _ => cloudy,
  };

  IconData icon({required bool isDay}) => isDay ? dayIcon : nightIcon;
}
