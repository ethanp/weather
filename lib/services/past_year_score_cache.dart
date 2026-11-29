import 'dart:convert';

import 'package:ethan_utils/ethan_utils.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../model/city.dart';

/// The past-year discomfort score of each city, kept on the device for the day
/// it was worked out. The year moves by one day each midnight, and fetching
/// and scoring 8,760 hours takes a moment, so a city is scored once a day.
class PastYearScoreCache(final SharedPreferences _preferences) {
  /// The score worked out on [day] for [city]; null if none was, or if it
  /// was worked out on another day.
  double? scoreComputedOn(City city, DateTime day) {
    final String? stored = _preferences.getString(_keyFor(city));
    if (stored == null) return null;
    final scoreJson = jsonDecode(stored) as Map<String, dynamic>;
    if (scoreJson['day'] != day.dayKey) return null;
    return (scoreJson['score'] as num).toDouble();
  }

  Future<void> save(City city, DateTime day, double score) =>
      _preferences.setString(
        _keyFor(city),
        jsonEncode({'day': day.dayKey, 'score': score}),
      );

  String _keyFor(City city) => 'past_year_score_${city.id}';
}
