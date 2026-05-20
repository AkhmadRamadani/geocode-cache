import 'package:hive_ce/hive_ce.dart';

part 'cached_place_search.g.dart';

/// A Hive-persisted model representing a cached place search result.
///
/// Each entry stores the normalised query string, the JSON-encoded results,
/// and a timestamp for TTL-based expiration.
@HiveType(typeId: 2)
class CachedPlaceSearch extends HiveObject {
  /// The normalised (lowercased, trimmed) search query.
  @HiveField(0)
  final String query;

  /// Each search result stored as a JSON-encoded string.
  @HiveField(1)
  final List<String> resultsJson;

  /// When this entry was created (used for TTL expiration).
  @HiveField(2)
  final DateTime timestamp;

  /// Creates a new [CachedPlaceSearch] entry.
  CachedPlaceSearch({
    required this.query,
    required this.resultsJson,
    required this.timestamp,
  });

  /// Whether this entry has expired given a [maxAge] duration.
  ///
  /// Returns `false` if [maxAge] is `null` (no expiration).
  bool isExpired(Duration? maxAge) {
    if (maxAge == null) return false;
    return DateTime.now().difference(timestamp) > maxAge;
  }

  /// Number of results in this cached entry.
  int get resultCount => resultsJson.length;

  @override
  String toString() =>
      'CachedPlaceSearch(query: "$query", results: $resultCount)';
}
