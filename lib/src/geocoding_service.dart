import 'dart:convert';
import 'dart:developer';
import 'dart:math' hide log;

import 'package:geocode_cache/src/cached_place_search.dart';
import 'package:geocoding/geocoding.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:http/http.dart' as http;

import 'cached_geocode.dart';
import 'geocode_cache_options.dart';

/// A geocoding service that caches reverse geocoding and place search results
/// locally using Hive CE to reduce API calls.
///
/// Coordinates within [GeocodeCacheOptions.cacheRadiusMeters] of a previously
/// resolved location are served from cache without hitting the geocoding API.
///
/// ## Usage
///
/// ```dart
/// // Configure (optional)
/// GeocodingService.instance.configure(
///   options: const GeocodeCacheOptions(cacheRadiusMeters: 15),
/// );
///
/// // Initialise once
/// await GeocodingService.instance.init();
///
/// // Use anywhere — caching is transparent
/// final address = await GeocodingService.instance
///     .getAddressFromCoordinates(lat, lon);
/// ```
///
/// ## Lifecycle
///
/// 1. Optionally call [configure] to set custom options.
/// 2. Call [init] once before using any other method.
/// 3. Call [dispose] when the service is no longer needed.
class GeocodingService {
  // ─── Singleton ────────────────────────────────────────────────────────────

  static GeocodingService? _instance;

  /// Returns the singleton instance of [GeocodingService].
  ///
  /// Creates a new instance on first access. After [dispose], accessing this
  /// getter creates a fresh instance that must be configured and initialised
  /// again.
  static GeocodingService get instance {
    _instance ??= GeocodingService._internal();
    return _instance!;
  }

  GeocodingService._internal();

  // ─── Configuration ────────────────────────────────────────────────────────

  GeocodeCacheOptions _options = const GeocodeCacheOptions();

  /// Configures the service with custom [options].
  ///
  /// Must be called **before** [init]. Throws [StateError] if called after
  /// initialisation.
  ///
  /// ```dart
  /// GeocodingService.instance.configure(
  ///   options: const GeocodeCacheOptions(
  ///     cacheRadiusMeters: 20,
  ///     maxAge: Duration(days: 7),
  ///   ),
  /// );
  /// ```
  void configure({GeocodeCacheOptions? options}) {
    if (isInitialised) {
      throw StateError(
        'Cannot configure GeocodingService after it has been initialised. '
        'Call dispose() first if you need to reconfigure.',
      );
    }
    if (options != null) _options = options;
  }

  /// The current configuration options.
  GeocodeCacheOptions get options => _options;

  Box<CachedGeocode>? _cacheBox;
  Box<CachedPlaceSearch>? _placeSearchBox;

  // ─── Lifecycle ────────────────────────────────────────────────────────────

  /// Initialises Hive and opens the cache boxes.
  ///
  /// Must be called once before any other method. Safe to call multiple times
  /// (subsequent calls are no-ops if already initialised).
  ///
  /// On startup, stale entries are evicted if [GeocodeCacheOptions.maxAge] is
  /// configured.
  ///
  /// Throws if Hive initialisation fails.
  Future<void> init() async {
    if (_cacheBox != null && _cacheBox!.isOpen) return;

    try {
      await Hive.initFlutter();

      if (!Hive.isAdapterRegistered(CachedGeocodeAdapter().typeId)) {
        Hive.registerAdapter(CachedGeocodeAdapter());
      }
      if (!Hive.isAdapterRegistered(CachedPlaceSearchAdapter().typeId)) {
        Hive.registerAdapter(CachedPlaceSearchAdapter());
      }

      _cacheBox = await Hive.openBox<CachedGeocode>(_options.boxName);
      _placeSearchBox = await Hive.openBox<CachedPlaceSearch>(
        '${_options.boxName}_place_search',
      );

      log('[GeocodingService] Cache initialised '
          '(${_cacheBox!.length} geocode entries, '
          '${_placeSearchBox!.length} place search entries).');

      // Evict stale entries on startup
      if (_options.maxAge != null) {
        final evicted = await evictEntriesOlderThan(_options.maxAge!);
        if (evicted > 0) {
          log('[GeocodingService] Evicted $evicted stale entries on init.');
        }
      }
    } catch (e, st) {
      log('[GeocodingService] Initialisation failed: $e', stackTrace: st);
      rethrow;
    }
  }

  /// Closes the underlying Hive boxes and resets the singleton instance.
  ///
  /// After calling this, [GeocodingService.instance] will return a fresh
  /// instance that must be configured and initialised again.
  Future<void> dispose() async {
    await _cacheBox?.close();
    await _placeSearchBox?.close();
    _cacheBox = null;
    _placeSearchBox = null;
    _instance = null;
  }

  // ─── Public API: Reverse Geocoding ────────────────────────────────────────

  /// Returns a human-readable address for the given [latitude] / [longitude].
  ///
  /// Checks the local cache first. If a cached result exists within
  /// [GeocodeCacheOptions.cacheRadiusMeters] and has not expired, it is
  /// returned without an API call.
  ///
  /// Returns `null` if the address could not be resolved.
  ///
  /// Throws [StateError] if [init] has not been called.
  Future<String?> getAddressFromCoordinates(
    double latitude,
    double longitude,
  ) async {
    _assertInitialised();

    // 1. Try cache
    final cached = _findInCache(latitude, longitude);
    if (cached != null) {
      log('[GeocodingService] Cache hit: ${cached.address}');
      return cached.address;
    }

    // 2. Fetch from platform geocoding API
    log('[GeocodingService] Cache miss — fetching from geocoding API...');
    try {
      final placemarks = await placemarkFromCoordinates(latitude, longitude);

      if (placemarks.isEmpty) return null;

      final place = placemarks.first;
      final address = _formatAddress(
        place.street,
        place.locality,
        place.administrativeArea,
        place.country,
      );

      await _saveToCache(latitude, longitude, address);
      log('[GeocodingService] Saved to cache: $address');

      return address;
    } catch (e) {
      log('[GeocodingService] Geocoding failed: $e');
      rethrow;
    }
  }

  // ─── Public API: Place Search ─────────────────────────────────────────────

  /// Searches for places matching [query] using Nominatim, with caching.
  ///
  /// Results are cached per normalised (lowercased, trimmed) query string.
  /// Cached results are returned if they haven't expired.
  ///
  /// Returns an empty list if the query is too short (< 2 characters) or
  /// if the search fails.
  ///
  /// Throws [StateError] if [init] has not been called.
  Future<List<Map<String, dynamic>>> searchPlaces(String query) async {
    _assertInitialised();

    final key = query.trim().toLowerCase();
    if (key.length < 2) return [];

    // 1. Try cache
    final cached = _placeSearchBox!.get(key);
    if (cached != null && !cached.isExpired(_options.maxAge)) {
      log('[GeocodingService] Place search cache hit: "$key"');
      return cached.resultsJson
          .map((s) => jsonDecode(s) as Map<String, dynamic>)
          .toList();
    }

    // 2. Fetch from Nominatim
    log('[GeocodingService] Place search cache miss — fetching: "$key"');
    try {
      final uri = Uri.parse(
        'https://nominatim.openstreetmap.org/search',
      ).replace(queryParameters: {
        'q': query.trim(),
        'format': 'json',
        'limit': '5',
        'accept-language': 'en',
      });

      final response = await http.get(uri, headers: {
        'User-Agent': _options.userAgent,
      });

      if (response.statusCode != 200) {
        log('[GeocodingService] Nominatim returned ${response.statusCode}');
        return [];
      }

      final list =
          (jsonDecode(response.body) as List).cast<Map<String, dynamic>>();

      // 3. Save to cache
      await _placeSearchBox!.put(
        key,
        CachedPlaceSearch(
          query: key,
          resultsJson: list.map((m) => jsonEncode(m)).toList(),
          timestamp: DateTime.now(),
        ),
      );
      log('[GeocodingService] Place search saved: "$key" '
          '(${list.length} results)');

      return list;
    } catch (e) {
      log('[GeocodingService] Place search failed: $e');
      return [];
    }
  }

  // ─── Public API: Cache Management ─────────────────────────────────────────

  /// Removes all entries from both geocode and place search caches.
  Future<void> clearCache() async {
    _assertInitialised();
    await _cacheBox!.clear();
    await _placeSearchBox!.clear();
    log('[GeocodingService] All caches cleared.');
  }

  /// Removes only geocode cache entries (preserves place search cache).
  Future<void> clearGeocodeCache() async {
    _assertInitialised();
    await _cacheBox!.clear();
    log('[GeocodingService] Geocode cache cleared.');
  }

  /// Removes only place search cache entries (preserves geocode cache).
  Future<void> clearPlaceSearchCache() async {
    _assertInitialised();
    await _placeSearchBox!.clear();
    log('[GeocodingService] Place search cache cleared.');
  }

  /// Removes geocode cache entries older than [age].
  ///
  /// Returns the number of evicted entries.
  Future<int> evictEntriesOlderThan(Duration age) async {
    _assertInitialised();

    final cutoff = DateTime.now().subtract(age);
    final staleKeys = _cacheBox!.keys.where((k) {
      final entry = _cacheBox!.get(k);
      return entry != null && entry.timestamp.isBefore(cutoff);
    }).toList();

    for (final k in staleKeys) {
      await _cacheBox!.delete(k);
    }

    if (staleKeys.isNotEmpty) {
      log('[GeocodingService] Evicted ${staleKeys.length} stale entries.');
    }
    return staleKeys.length;
  }

  /// Number of entries currently in the geocode cache.
  int get cacheSize => _cacheBox?.length ?? 0;

  /// Number of entries currently in the place search cache.
  int get placeSearchCacheSize => _placeSearchBox?.length ?? 0;

  /// Whether the service has been initialised and is ready to use.
  bool get isInitialised => _cacheBox != null && _cacheBox!.isOpen;

  /// Read-only list of all cached geocode entries.
  ///
  /// Useful for debugging or displaying cache contents.
  List<CachedGeocode> get allCachedEntries => _cacheBox?.values.toList() ?? [];

  // ─── Private helpers ──────────────────────────────────────────────────────

  void _assertInitialised() {
    if (!isInitialised) {
      throw StateError(
        'GeocodingService is not initialised. Call init() first.',
      );
    }
  }

  CachedGeocode? _findInCache(double latitude, double longitude) {
    for (final cached in _cacheBox!.values) {
      // Skip expired entries
      if (cached.isExpired(_options.maxAge)) continue;

      final dist = _haversineMeters(
        latitude,
        longitude,
        cached.latitude,
        cached.longitude,
      );

      if (dist <= _options.cacheRadiusMeters) return cached;
    }
    return null;
  }

  Future<void> _saveToCache(
    double latitude,
    double longitude,
    String address,
  ) async {
    // Evict oldest entry if at capacity (FIFO)
    if (_cacheBox!.length >= _options.maxCacheSize) {
      final oldestKey = _cacheBox!.keys.first;
      await _cacheBox!.delete(oldestKey);
      log('[GeocodingService] Evicted oldest entry (cap: ${_options.maxCacheSize})');
    }

    final entry = CachedGeocode(
      latitude: latitude,
      longitude: longitude,
      address: address,
      timestamp: DateTime.now(),
    );
    await _cacheBox!.add(entry);
  }

  String _formatAddress(
    String? street,
    String? locality,
    String? administrativeArea,
    String? country,
  ) {
    if (_options.addressFormatter != null) {
      return _options.addressFormatter!(
        street,
        locality,
        administrativeArea,
        country,
      );
    }

    return [street, locality, administrativeArea, country]
        .where((p) => p != null && p.isNotEmpty)
        .join(', ');
  }

  /// Haversine distance between two coordinates, in metres.
  double _haversineMeters(
    double lat1,
    double lon1,
    double lat2,
    double lon2,
  ) {
    const earthRadius = 6371000.0;
    final dLat = _toRadians(lat2 - lat1);
    final dLon = _toRadians(lon2 - lon1);

    final a = sin(dLat / 2) * sin(dLat / 2) +
        cos(_toRadians(lat1)) *
            cos(_toRadians(lat2)) *
            sin(dLon / 2) *
            sin(dLon / 2);

    return earthRadius * 2 * atan2(sqrt(a), sqrt(1 - a));
  }

  double _toRadians(double degrees) => degrees * pi / 180;
}
