import 'city.dart';

/// The user's portfolio of cities, which one is current, and which are
/// switched off the cities chart (they stay in the table).
class const SavedCities({
  required final List<City> cities,
  required final int? currentCityId,
  final Set<City> citiesHiddenFromChart = const {},
}) {
  /// The current city, else the first saved one, else null for an empty portfolio.
  City? get currentCity {
    for (final city in cities) {
      if (city.id == currentCityId) return city;
    }
    return cities.firstOrNull;
  }
}
