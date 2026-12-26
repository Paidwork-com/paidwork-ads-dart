/// The API refused a request or did not answer with JSON.
class PaidworkAdsException implements Exception {
  /// Made by the client from an answer of the API.
  const PaidworkAdsException(
    this.statusCode,
    this.code,
    this.message, {
    this.field,
    this.requestId,
    this.retryAfter,
    this.error = const {},
  });

  /// HTTP status, for example 402 when the balance is too low.
  final int statusCode;

  /// Short name of the error, for example `insufficient_scope` or `key_limit_daily`.
  final String code;

  /// What went wrong, in English.
  final String message;

  /// The field that was refused, when there is one.
  final String? field;

  /// Give this to Paidwork support when you report a problem.
  final String? requestId;

  /// How long to wait after "too many requests" (429).
  final Duration? retryAfter;

  /// Everything the API said about the error.
  final Map<String, Object?> error;

  @override
  String toString() => 'PaidworkAdsException($statusCode $code): $message'
      '${field == null ? '' : ' [field: $field]'}'
      '${requestId == null ? '' : ' [request: $requestId]'}';
}
