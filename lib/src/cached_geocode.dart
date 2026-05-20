import 'package:hive_ce/hive.dart';

part 'cached_geocode.g.dart';

/// A Hive-persisted model representing a cached reverse geocoding result.
///
/// Each entry stores the original coordinates, the resolved address string,
/// and a timestamp for TTL-based expiration.
@HiveType(typeId: 0)
class CachedGeocode extends HiveObject {
  /// The latitude of the geocoded location.
  @HiveField(0)
  final double latitude;

  /// The longitude of the geocoded location.
  @HiveField(1)
  final double longitude;

  /// The resolved human-readable address.
  @HiveField(2)
  final String address;

  /// When this entry was created (used for TTL expiration).
  @HiveField(3)
  final DateTime timestamp;

  /// Creates a new [CachedGeocode] entry.
  CachedGeocode({
    required this.latitude,
    required this.longitude,
    required this.address,
    required this.timestamp,
  });

  /// Whether this entry has expired given a [maxAge] duration.
  ///
  /// Returns `false` if [maxAge] is `null` (no expiration).
  bool isExpired(Duration? maxAge) {
    if (maxAge == null) return false;
    return DateTime.now().difference(timestamp) > maxAge;
  }

  @override
  String toString() =>
      'CachedGeocode(lat: $latitude, lon: $longitude, address: "$address")';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CachedGeocode &&
          runtimeType == other.runtimeType &&
          latitude == other.latitude &&
          longitude == other.longitude &&
          address == other.address;

  @override
  int get hashCode => Object.hash(latitude, longitude, address);
}
