import 'package:meta/meta.dart';

/// A composable OData `$filter` expression.
///
/// Build expressions fluently and combine them with [and] / [or]:
///
/// ```dart
/// final f = Filter.equals('state', 'NSW')
///     .and(Filter.greaterThan('age', 21));
/// // -> state eq 'NSW' and age gt 21
/// ```
///
/// String values are quoted and single-quotes are escaped per the OData
/// specification (a literal `'` is doubled). Numbers and booleans are emitted
/// unquoted.
@immutable
class Filter {
  const Filter._(this._expression);

  final String _expression;

  // --- Comparison operators -------------------------------------------------

  /// `field eq value`.
  factory Filter.equals(String field, Object? value) =>
      Filter._('$field eq ${_lit(value)}');

  /// `field ne value`.
  factory Filter.notEquals(String field, Object? value) =>
      Filter._('$field ne ${_lit(value)}');

  /// `field gt value`.
  factory Filter.greaterThan(String field, Object value) =>
      Filter._('$field gt ${_lit(value)}');

  /// `field ge value`.
  factory Filter.greaterOrEqual(String field, Object value) =>
      Filter._('$field ge ${_lit(value)}');

  /// `field lt value`.
  factory Filter.lessThan(String field, Object value) =>
      Filter._('$field lt ${_lit(value)}');

  /// `field le value`.
  factory Filter.lessOrEqual(String field, Object value) =>
      Filter._('$field le ${_lit(value)}');

  // --- String functions -----------------------------------------------------

  /// `contains(field, 'value')`.
  factory Filter.contains(String field, String value) =>
      Filter._('contains($field,${_lit(value)})');

  /// `startswith(field, 'value')`.
  factory Filter.startsWith(String field, String value) =>
      Filter._('startswith($field,${_lit(value)})');

  /// `endswith(field, 'value')`.
  factory Filter.endsWith(String field, String value) =>
      Filter._('endswith($field,${_lit(value)})');

  /// A raw filter fragment, used as-is. Escaping is the caller's responsibility.
  factory Filter.raw(String expression) => Filter._(expression);

  // --- Logical combinators --------------------------------------------------

  /// Combines this with [other] using `and`, wrapping each side in parentheses.
  Filter and(Filter other) =>
      Filter._('($_expression) and (${other._expression})');

  /// Combines this with [other] using `or`, wrapping each side in parentheses.
  Filter or(Filter other) =>
      Filter._('($_expression) or (${other._expression})');

  /// Negates this expression: `not (expr)`.
  Filter not() => Filter._('not ($_expression)');

  /// The rendered OData filter string (unencoded). The client URL-encodes it.
  String toExpression() => _expression;

  @override
  String toString() => _expression;

  static String _lit(Object? value) {
    if (value == null) return 'null';
    if (value is num || value is bool) return '$value';
    final escaped = value.toString().replaceAll("'", "''");
    return "'$escaped'";
  }
}
