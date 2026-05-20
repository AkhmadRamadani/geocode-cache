/// Configuration options for [GeocodingService].
///
/// All options have sensible defaults and can be overridden via
/// [GeocodingService.configure].
///
/// ```dart
/// const options = GeocodeCacheOptions(
///   cacheRadiusMeters: 20,
///   maxAge: Duration(days: 7),
///   maxCacheSize: 500,
/// );
/// ```
class GeocodeCacheOptions {
  /// Radius in meters within which a cached result is considered a match.
  ///
  /// When a new coordinate is requested, the cache is searched for any entry
  /// within this distance (using the Haversine formula). If found, the cached
  /// address is returned without an API call.
  ///
  /// Defaults to `10.0` meters.
  final double cacheRadiusMeters;

  /// Name of the Hive box used to persist geocode results.
  ///
  /// Change this if you need multiple isolated caches (e.g. per user).
  ///
  /// Defaults to `'geocode_cache'`.
  final String boxName;

  /// Maximum age of a cached entry before it is treated as stale.
  ///
  /// Stale entries are skipped during lookup and evicted on [init].
  /// Set to `null` to never expire entries.
  ///
  /// Defaults to `null` (no expiration).
  final Duration? maxAge;

  /// User-Agent string sent with HTTP requests to Nominatim.
  ///
  /// Nominatim requires a valid User-Agent. Provide your app name and
  /// contact info for production use.
  ///
  /// Defaults to `'geocode_cache/1.0'`.
  final String userAgent;

  /// Maximum number of entries to keep in the geocode cache.
  ///
  /// When the limit is reached, the oldest entry is evicted (FIFO).
  ///
  /// Defaults to `250`.
  final int maxCacheSize;

  /// Custom address formatter callback.
  ///
  /// Receives the placemark fields and returns the formatted address string.
  /// When `null`, the default format is used:
  /// `"<street>, <locality>, <administrativeArea>, <country>"` (empty parts
  /// are omitted).
  ///
  /// Example:
  /// ```dart
  /// addressFormatter: (street, locality, state, country) =>
  ///     '$locality, $country',
  /// ```
  final String Function(
    String? street,
    String? locality,
    String? administrativeArea,
    String? country,
  )? addressFormatter;

  /// Creates a new [GeocodeCacheOptions] instance.
  ///
  /// All parameters are optional and have sensible defaults.
  const GeocodeCacheOptions({
    this.cacheRadiusMeters = 10.0,
    this.boxName = 'geocode_cache',
    this.maxAge,
    this.userAgent = 'geocode_cache/1.0',
    this.addressFormatter,
    this.maxCacheSize = 250,
  })  : assert(cacheRadiusMeters > 0, 'cacheRadiusMeters must be positive'),
        assert(maxCacheSize > 0, 'maxCacheSize must be positive');

  /// Creates a copy of this options with the given fields replaced.
  GeocodeCacheOptions copyWith({
    double? cacheRadiusMeters,
    String? boxName,
    Duration? maxAge,
    String? userAgent,
    int? maxCacheSize,
    String Function(
      String? street,
      String? locality,
      String? administrativeArea,
      String? country,
    )? addressFormatter,
  }) {
    return GeocodeCacheOptions(
      cacheRadiusMeters: cacheRadiusMeters ?? this.cacheRadiusMeters,
      boxName: boxName ?? this.boxName,
      maxAge: maxAge ?? this.maxAge,
      userAgent: userAgent ?? this.userAgent,
      maxCacheSize: maxCacheSize ?? this.maxCacheSize,
      addressFormatter: addressFormatter ?? this.addressFormatter,
    );
  }

  @override
  String toString() => 'GeocodeCacheOptions('
      'radius: ${cacheRadiusMeters}m, '
      'box: $boxName, '
      'maxAge: $maxAge, '
      'maxSize: $maxCacheSize)';
}
