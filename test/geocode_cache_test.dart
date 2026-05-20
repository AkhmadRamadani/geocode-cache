import 'package:flutter_test/flutter_test.dart';
import 'package:geocode_cache/geocode_cache.dart';

void main() {
  group('GeocodeCacheOptions', () {
    test('has sensible defaults', () {
      const opts = GeocodeCacheOptions();
      expect(opts.cacheRadiusMeters, 10.0);
      expect(opts.boxName, 'geocode_cache');
      expect(opts.maxAge, isNull);
      expect(opts.maxCacheSize, 250);
      expect(opts.userAgent, 'geocode_cache/1.0');
      expect(opts.addressFormatter, isNull);
    });

    test('accepts custom values', () {
      const opts = GeocodeCacheOptions(
        cacheRadiusMeters: 50,
        boxName: 'my_box',
        maxAge: Duration(days: 7),
        maxCacheSize: 1000,
        userAgent: 'TestApp/1.0',
      );
      expect(opts.cacheRadiusMeters, 50);
      expect(opts.boxName, 'my_box');
      expect(opts.maxAge, const Duration(days: 7));
      expect(opts.maxCacheSize, 1000);
      expect(opts.userAgent, 'TestApp/1.0');
    });

    test('copyWith creates modified copy', () {
      const original = GeocodeCacheOptions(
        cacheRadiusMeters: 10,
        boxName: 'original',
      );
      final copy = original.copyWith(
        cacheRadiusMeters: 20,
      );
      expect(copy.cacheRadiusMeters, 20);
      expect(copy.boxName, 'original'); // unchanged
    });

    test('toString returns readable representation', () {
      const opts = GeocodeCacheOptions();
      expect(opts.toString(), contains('radius: 10.0m'));
      expect(opts.toString(), contains('box: geocode_cache'));
    });
  });

  group('CachedGeocode', () {
    test('isExpired returns false when maxAge is null', () {
      final entry = CachedGeocode(
        latitude: 0,
        longitude: 0,
        address: 'Test',
        timestamp: DateTime.now().subtract(const Duration(days: 365)),
      );
      expect(entry.isExpired(null), isFalse);
    });

    test('isExpired returns true for old entries', () {
      final entry = CachedGeocode(
        latitude: 0,
        longitude: 0,
        address: 'Test',
        timestamp: DateTime.now().subtract(const Duration(days: 10)),
      );
      expect(entry.isExpired(const Duration(days: 7)), isTrue);
    });

    test('isExpired returns false for fresh entries', () {
      final entry = CachedGeocode(
        latitude: 0,
        longitude: 0,
        address: 'Test',
        timestamp: DateTime.now(),
      );
      expect(entry.isExpired(const Duration(days: 7)), isFalse);
    });

    test('equality based on coordinates and address', () {
      final a = CachedGeocode(
        latitude: 1.0,
        longitude: 2.0,
        address: 'Test',
        timestamp: DateTime.now(),
      );
      final b = CachedGeocode(
        latitude: 1.0,
        longitude: 2.0,
        address: 'Test',
        timestamp: DateTime.now().subtract(const Duration(hours: 1)),
      );
      expect(a, equals(b));
    });

    test('toString returns readable representation', () {
      final entry = CachedGeocode(
        latitude: -8.67,
        longitude: 115.21,
        address: 'Ubud, Bali',
        timestamp: DateTime.now(),
      );
      expect(entry.toString(), contains('-8.67'));
      expect(entry.toString(), contains('Ubud, Bali'));
    });
  });

  group('CachedPlaceSearch', () {
    test('isExpired returns false when maxAge is null', () {
      final entry = CachedPlaceSearch(
        query: 'test',
        resultsJson: ['{}'],
        timestamp: DateTime.now().subtract(const Duration(days: 365)),
      );
      expect(entry.isExpired(null), isFalse);
    });

    test('resultCount returns correct count', () {
      final entry = CachedPlaceSearch(
        query: 'test',
        resultsJson: ['{}', '{}', '{}'],
        timestamp: DateTime.now(),
      );
      expect(entry.resultCount, 3);
    });
  });

  group('GeocodingService', () {
    test('throws StateError if not initialised', () {
      expect(
        () => GeocodingService.instance.getAddressFromCoordinates(0, 0),
        throwsStateError,
      );
    });

    test('isInitialised is false before init()', () {
      expect(GeocodingService.instance.isInitialised, isFalse);
    });

    test('cacheSize returns 0 before init()', () {
      expect(GeocodingService.instance.cacheSize, 0);
    });

    test('placeSearchCacheSize returns 0 before init()', () {
      expect(GeocodingService.instance.placeSearchCacheSize, 0);
    });

    test('allCachedEntries returns empty list before init()', () {
      expect(GeocodingService.instance.allCachedEntries, isEmpty);
    });
  });
}
