import 'city.dart';

/// The user's portfolio of cities and which one is current.
class const SavedCities({
  required final List<City> cities,
  required final int? currentCityId,
}) {
  /// The current city, else the first saved one, else null for an empty portfolio.
  City? get currentCity {
    for (final city in cities) {
      if (city.id == currentCityId) return city;
    }
    return cities.firstOrNull;
  }
}
