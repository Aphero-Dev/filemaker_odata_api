/// Exceptions thrown by the FileMaker OData API client.
library;

/// Base class for all errors surfaced by this package.
class ODataException implements Exception {
  /// Creates an [ODataException].
  const ODataException(this.message, {this.statusCode, this.code});

  /// Human-readable description of what went wrong.
  final String message;

  /// HTTP status code, when available.
  final int? statusCode;

  /// OData / FileMaker error code from the response body, when available.
  final String? code;

  @override
  String toString() => 'ODataException('
      '${statusCode != null ? 'status: $statusCode, ' : ''}'
      '${code != null ? 'code: $code, ' : ''}$message)';
}

/// Thrown when authentication fails (HTTP 401).
class ODataAuthException extends ODataException {
  /// Creates an [ODataAuthException].
  const ODataAuthException(super.message, {super.statusCode = 401, super.code});
}

/// Thrown when a requested entity or table is not found (HTTP 404).
class ODataNotFoundException extends ODataException {
  /// Creates an [ODataNotFoundException].
  const ODataNotFoundException(
    super.message, {
    super.statusCode = 404,
    super.code,
  });
}

/// Thrown when the host is unreachable or returns a non-JSON / transport error.
class ODataTransportException extends ODataException {
  /// Creates an [ODataTransportException].
  const ODataTransportException(super.message, {super.statusCode, super.code});
}
