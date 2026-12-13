import 'package:ethan_utils/ethan_utils.dart';
import 'package:powersync/powersync.dart';

import '../model/city.dart';
import '../model/saved_cities.dart';

/// The portfolio in the synced `saved_cities` table. A city's row id is its
/// Open-Meteo geocoding id. Removed cities stay as soft-deleted rows so the
/// removal syncs; adding one back revives its row.
class SavedCitiesDao(final PowerSyncDatabase _powerSync) {
  Stream<SavedCities> watch() => _powerSync
      .watch(
        'SELECT * FROM saved_cities WHERE is_deleted = 0 '
        'ORDER BY sort_order ASC',
      )
      .map(_savedCitiesFrom);

  /// Adds [city] to the end of the portfolio; it becomes current when the
  /// portfolio has no current city. Adding a city already saved changes nothing.
  Future<void> addCity(City city) => _powerSync.writeTransaction((tx) async {
    final String cityRowId = '${city.id}';
    final alreadySaved = await tx.getOptional(
      'SELECT id FROM saved_cities WHERE id = ? AND is_deleted = 0',
      [cityRowId],
    );
    if (alreadySaved != null) return;
    final portfolioRow = await tx.get(
      'SELECT COALESCE(MAX(sort_order), -1) + 1 AS next_sort_order, '
      'COALESCE(MAX(is_current), 0) AS has_current_city '
      'FROM saved_cities WHERE is_deleted = 0',
    );
    final String nowIso = DateTime.now().toUtc().toIso8601String();
    await tx.execute(
      'INSERT OR REPLACE INTO saved_cities '
      '(id, name, region, country, latitude, longitude, sort_order, '
      'is_current, is_hidden_from_chart, created_at, updated_at, is_deleted) '
      'VALUES (?, ?, ?, ?, ?, ?, ?, ?, 0, ?, ?, 0)',
      [
        cityRowId,
        city.name,
        city.region,
        city.country,
        city.latitude,
        city.longitude,
        portfolioRow['next_sort_order'],
        portfolioRow['has_current_city'] == 0 ? 1 : 0,
        nowIso,
        nowIso,
      ],
    );
  });

  /// Removes [city]; if it was current, the first remaining city becomes current.
  Future<void> removeCity(City city) => _powerSync.writeTransaction((tx) async {
    final String nowIso = DateTime.now().toUtc().toIso8601String();
    await tx.execute(
      'UPDATE saved_cities SET is_deleted = 1, is_current = 0, updated_at = ? '
      'WHERE id = ?',
      [nowIso, '${city.id}'],
    );
    await tx.execute(
      'UPDATE saved_cities SET is_current = 1, updated_at = ? '
      'WHERE id = (SELECT id FROM saved_cities WHERE is_deleted = 0 '
      'ORDER BY sort_order ASC LIMIT 1) '
      'AND NOT EXISTS '
      '(SELECT 1 FROM saved_cities WHERE is_deleted = 0 AND is_current = 1)',
      [nowIso],
    );
  });

  Future<void> makeCurrent(City city) async {
    await _powerSync.execute(
      'UPDATE saved_cities SET is_current = (id = ?), updated_at = ? '
      'WHERE is_deleted = 0 AND is_current != (id = ?)',
      ['${city.id}', DateTime.now().toUtc().toIso8601String(), '${city.id}'],
    );
  }

  /// Switches [city]'s line off the cities chart, or back on. The city stays
  /// in the portfolio and its table row.
  Future<void> setHiddenFromChart(City city, {required bool isHidden}) =>
      _powerSync.execute(
        'UPDATE saved_cities SET is_hidden_from_chart = ?, updated_at = ? '
        'WHERE id = ?',
        [
          isHidden ? 1 : 0,
          DateTime.now().toUtc().toIso8601String(),
          '${city.id}',
        ],
      );

  static SavedCities _savedCitiesFrom(List<Map<String, dynamic>> cityRows) {
    final currentCityRow = cityRows
        .where((cityRow) => cityRow['is_current'] == 1)
        .firstOrNull;
    return SavedCities(
      cities: cityRows.mapL(_cityFrom),
      currentCityId: currentCityRow == null
          ? null
          : int.parse(currentCityRow['id'] as String),
      citiesHiddenFromChart: cityRows
          .where((cityRow) => cityRow['is_hidden_from_chart'] == 1)
          .map(_cityFrom)
          .toSet(),
    );
  }

  static City _cityFrom(Map<String, dynamic> cityRow) => City(
    id: int.parse(cityRow['id'] as String),
    name: cityRow['name'] as String,
    region: cityRow['region'] as String?,
    country: cityRow['country'] as String,
    latitude: (cityRow['latitude'] as num).toDouble(),
    longitude: (cityRow['longitude'] as num).toDouble(),
  );
}
