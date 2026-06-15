import 'package:meta/meta.dart';

/// The result of an OData entity-set query.
///
/// OData returns rows as a JSON array under the `value` key, optionally with
/// `@odata.count` (when `$count=true` is requested) and `@odata.nextLink`
/// (for server-driven paging).
@immutable
class ODataResult {
  /// Creates an [ODataResult].
  const ODataResult({
    required this.rows,
    this.count,
    this.nextLink,
  });

  /// Builds a result from a decoded OData response body.
  factory ODataResult.fromJson(Map<String, dynamic> json) {
    final value = (json['value'] as List?) ?? const [];
    return ODataResult(
      rows: value
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList(growable: false),
      count: _parseCount(json['@odata.count']),
      nextLink: json['@odata.nextLink'] as String?,
    );
  }

  static int? _parseCount(Object? raw) {
    if (raw == null) return null;
    if (raw is int) return raw;
    if (raw is num) return raw.toInt();
    return int.tryParse('$raw');
  }

  /// The returned rows, each a field-name to value map.
  final List<Map<String, dynamic>> rows;

  /// Total matching count, present only when `$count=true` was requested.
  final int? count;

  /// URL for the next page, present under server-driven paging.
  final String? nextLink;

  /// Whether any rows were returned.
  bool get isEmpty => rows.isEmpty;
}

/// Sort direction for an [OrderBy].
enum OrderDirection {
  /// Ascending order (`asc`).
  asc,

  /// Descending order (`desc`).
  desc,
}

/// A single `$orderby` clause.
@immutable
class OrderBy {
  /// Creates an [OrderBy].
  const OrderBy(this.field, [this.direction = OrderDirection.asc]);

  /// The field to order by.
  final String field;

  /// The direction to order in.
  final OrderDirection direction;

  /// Renders to OData syntax, e.g. `name asc`.
  String toClause() =>
      '$field ${direction == OrderDirection.asc ? 'asc' : 'desc'}';
}
