import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../model/city.dart';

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

/// Persists [SavedCities] on the device (shared preferences). Nothing leaves
/// the device.
class SavedCitiesStore(final SharedPreferences _preferences) {
  static const _citiesKey = 'saved_cities';
  static const _currentCityIdKey = 'current_city_id';

  SavedCities load() {
    final cityJsonStrings = _preferences.getStringList(_citiesKey) ?? const [];
    return SavedCities(
      cities: [
        for (final cityJsonString in cityJsonStrings)
          City.fromJson(jsonDecode(cityJsonString) as Map<String, dynamic>),
      ],
      currentCityId: _preferences.getInt(_currentCityIdKey),
    );
  }

  Future<void> save(SavedCities savedCities) async {
    await _preferences.setStringList(_citiesKey, [
      for (final city in savedCities.cities) jsonEncode(city.toJson()),
    ]);
    final currentCityId = savedCities.currentCityId;
    if (currentCityId == null) {
      await _preferences.remove(_currentCityIdKey);
      return;
    }
    await _preferences.setInt(_currentCityIdKey, currentCityId);
  }
}
