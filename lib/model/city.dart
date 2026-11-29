/// A place the forecast is for. Identified by its Open-Meteo geocoding id.
class const City({
  required final int id,
  required final String name,
  required final String? region,
  required final String country,
  required final double latitude,
  required final double longitude,
}) {
  factory fromGeocodingJson(Map<String, dynamic> cityJson) => City(
    id: cityJson['id'] as int,
    name: cityJson['name'] as String,
    region: cityJson['admin1'] as String?,
    country: cityJson['country'] as String? ?? '',
    latitude: (cityJson['latitude'] as num).toDouble(),
    longitude: (cityJson['longitude'] as num).toDouble(),
  );

  factory fromJson(Map<String, dynamic> cityJson) => City(
    id: cityJson['id'] as int,
    name: cityJson['name'] as String,
    region: cityJson['region'] as String?,
    country: cityJson['country'] as String,
    latitude: (cityJson['latitude'] as num).toDouble(),
    longitude: (cityJson['longitude'] as num).toDouble(),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'region': region,
    'country': country,
    'latitude': latitude,
    'longitude': longitude,
  };

  /// "Region, Country", or just the country when the place has no region.
  String get locationCaption => [
    region,
    country,
  ].where((part) => part != null && part.isNotEmpty).join(', ');

  @override
  bool operator ==(Object other) => other is City && other.id == id;

  @override
  int get hashCode => id.hashCode;
}
