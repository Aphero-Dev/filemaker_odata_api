import 'dart:convert';

import 'package:http/http.dart' as http;

import 'exceptions.dart';
import 'filter.dart';
import 'models.dart';

/// A client for the Claris FileMaker OData v4 API.
///
/// This package is not affiliated with or endorsed by Claris International Inc.
///
/// Unlike the FileMaker Data API, OData uses HTTP Basic authentication on every
/// request, so there is no session token to manage. Entity sets map to
/// FileMaker base tables (not layouts).
///
/// ```dart
/// final od = ODataClient(
///   host: 'https://fms.example.com',
///   database: 'Contacts',
///   username: 'admin',
///   password: 'secret',
/// );
///
/// final result = await od.query(
///   table: 'Contacts',
///   filter: Filter.equals('state', 'NSW'),
///   orderBy: [const OrderBy('name')],
///   top: 50,
///   count: true,
/// );
/// print('${result.rows.length} of ${result.count}');
/// ```
class ODataClient {
  /// Creates an [ODataClient].
  ///
  /// [host] is the base URL of the FileMaker host, e.g.
  /// `https://fms.example.com`. [version] is the OData path segment and
  /// defaults to `v4`.
  ODataClient({
    required String host,
    required this.database,
    required this.username,
    required this.password,
    this.version = 'v4',
    http.Client? httpClient,
  })  : _host = host.replaceAll(RegExp(r'/+$'), ''),
        _http = httpClient ?? http.Client(),
        _ownsClient = httpClient == null;

  final String _host;

  /// The hosted database name (the `.fmp12` file name, without extension).
  final String database;

  /// Account name used for Basic authentication.
  final String username;

  /// Password used for Basic authentication.
  final String password;

  /// OData version path segment, e.g. `v4`.
  final String version;

  final http.Client _http;
  final bool _ownsClient;

  String get _base =>
      '$_host/fmi/odata/$version/${Uri.encodeComponent(database)}';

  Map<String, String> get _headers => {
        'Authorization':
            'Basic ${base64Encode(utf8.encode('$username:$password'))}',
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      };

  /// Closes the underlying HTTP client if it was created internally.
  void close() {
    if (_ownsClient) _http.close();
  }

  // ---------------------------------------------------------------------------
  // Reads
  // ---------------------------------------------------------------------------

  /// Queries an entity set ([table]) with OData query options.
  ///
  /// [filter] becomes `$filter`, [select] becomes `$select`, [orderBy] becomes
  /// `$orderby`, [top]/[skip] become `$top`/`$skip`, [count] becomes
  /// `$count=true`, and [expand] becomes `$expand`.
  Future<ODataResult> query({
    required String table,
    Filter? filter,
    List<String> select = const [],
    List<OrderBy> orderBy = const [],
    int? top,
    int? skip,
    bool count = false,
    List<String> expand = const [],
  }) async {
    // OData system query options must keep a literal `$` in the key; FileMaker
    // does not honour the percent-encoded `%24count` that Uri.replace would
    // produce. So the query string is assembled manually: the `$key` is kept
    // literal and only the value is percent-encoded.
    final parts = <String>[
      if (filter != null)
        '\$filter=${Uri.encodeComponent(filter.toExpression())}',
      if (select.isNotEmpty)
        '\$select=${Uri.encodeComponent(select.join(','))}',
      if (orderBy.isNotEmpty)
        '\$orderby='
            '${Uri.encodeComponent(orderBy.map((o) => o.toClause()).join(','))}',
      if (top != null) '\$top=$top',
      if (skip != null) '\$skip=$skip',
      if (count) '\$count=true',
      if (expand.isNotEmpty)
        '\$expand=${Uri.encodeComponent(expand.join(','))}',
    ];
    final query = parts.isEmpty ? '' : '?${parts.join('&')}';
    final uri = Uri.parse('$_base/${Uri.encodeComponent(table)}$query');
    final body = await _get(uri);
    return ODataResult.fromJson(body);
  }

  /// Gets a single entity from [table] by its primary key [id].
  ///
  /// String keys are quoted automatically; numeric keys are emitted bare.
  Future<Map<String, dynamic>> getById({
    required String table,
    required Object id,
  }) async {
    final key = id is num ? '$id' : "'${id.toString().replaceAll("'", "''")}'";
    final uri = Uri.parse('$_base/${Uri.encodeComponent(table)}($key)');
    return _get(uri);
  }

  // ---------------------------------------------------------------------------
  // Writes
  // ---------------------------------------------------------------------------

  /// Creates a record in [table] from [fields]. Returns the created entity.
  Future<Map<String, dynamic>> create({
    required String table,
    required Map<String, dynamic> fields,
  }) async {
    final uri = Uri.parse('$_base/${Uri.encodeComponent(table)}');
    final res = await _send(
      () => _http.post(uri, headers: _headers, body: jsonEncode(fields)),
    );
    return _decodeOrThrow(res);
  }

  /// Updates the record [id] in [table] with [fields] (PATCH / merge).
  Future<void> update({
    required String table,
    required Object id,
    required Map<String, dynamic> fields,
  }) async {
    final key = id is num ? '$id' : "'${id.toString().replaceAll("'", "''")}'";
    final uri = Uri.parse('$_base/${Uri.encodeComponent(table)}($key)');
    final res = await _send(
      () => _http.patch(uri, headers: _headers, body: jsonEncode(fields)),
    );
    _throwIfError(res);
  }

  /// Deletes the record [id] from [table].
  Future<void> delete({
    required String table,
    required Object id,
  }) async {
    final key = id is num ? '$id' : "'${id.toString().replaceAll("'", "''")}'";
    final uri = Uri.parse('$_base/${Uri.encodeComponent(table)}($key)');
    final res = await _send(() => _http.delete(uri, headers: _headers));
    _throwIfError(res);
  }

  // ---------------------------------------------------------------------------
  // Metadata
  // ---------------------------------------------------------------------------

  /// Returns the list of table (entity set) names in the database.
  Future<List<String>> tables() async {
    final body = await _get(Uri.parse(_base));
    final value = (body['value'] as List?) ?? const [];
    return value
        .map((e) => (e as Map)['name'] as String)
        .toList(growable: false);
  }

  /// Returns the raw `$metadata` document as a string (EDM XML).
  Future<String> metadata() async {
    final uri = Uri.parse('$_base/\$metadata');
    final res = await _send(
      () => _http.get(uri, headers: {..._headers, 'Accept': 'application/xml'}),
    );
    _throwIfError(res);
    return res.body;
  }

  // ---------------------------------------------------------------------------
  // Internals
  // ---------------------------------------------------------------------------

  Future<Map<String, dynamic>> _get(Uri uri) async {
    final res = await _send(() => _http.get(uri, headers: _headers));
    return _decodeOrThrow(res);
  }

  Future<http.Response> _send(Future<http.Response> Function() fn) async {
    try {
      return await fn();
    } on http.ClientException catch (e) {
      throw ODataTransportException(e.message);
    } catch (e) {
      throw ODataTransportException('$e');
    }
  }

  Map<String, dynamic> _decodeOrThrow(http.Response res) {
    _throwIfError(res);
    if (res.body.isEmpty) return const {};
    try {
      return Map<String, dynamic>.from(jsonDecode(res.body) as Map);
    } catch (_) {
      throw ODataTransportException(
        'Non-JSON response (HTTP ${res.statusCode})',
        statusCode: res.statusCode,
      );
    }
  }

  void _throwIfError(http.Response res) {
    if (res.statusCode >= 200 && res.statusCode < 300) return;

    String message = 'HTTP ${res.statusCode}';
    String? code;
    try {
      final decoded = jsonDecode(res.body);
      if (decoded is Map && decoded['error'] is Map) {
        final error = decoded['error'] as Map;
        message = '${error['message'] ?? message}';
        code = error['code'] as String?;
      }
    } catch (_) {
      // Body wasn't JSON; keep the generic message.
    }

    switch (res.statusCode) {
      case 401:
        throw ODataAuthException(message, code: code);
      case 404:
        throw ODataNotFoundException(message, code: code);
      default:
        throw ODataException(message, statusCode: res.statusCode, code: code);
    }
  }
}
