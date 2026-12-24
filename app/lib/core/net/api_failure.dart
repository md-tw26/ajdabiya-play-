import 'package:ajdabiya_play/core/net/json.dart';

/// Why a request did not work. [code] is the server's own word for it
/// ("slot_taken", "insufficient_funds" …) or one of the app's: [offline],
/// [timeout], [broken]. `failure_text.dart` turns it into a sentence.
class ApiFailure implements Exception {
  const ApiFailure(this.code, {this.status = 0, this.message = '', this.data = const <String, dynamic>{}});

  /// From the server's `{"error": {"code", "message", …}}`.
  factory ApiFailure.fromAnswer(int status, Object? body) {
    final Json error = asJson(asJson(body)?['error']) ?? const <String, dynamic>{};
    return ApiFailure(
      error.textOrNull('code') ?? broken,
      status: status,
      message: error.text('message'),
      data: error,
    );
  }

  static const String offline = 'offline';
  static const String timeout = 'timeout';
  static const String broken = 'server_error';

  final String code;
  final int status;

  /// The server's English explanation, for logs.
  final String message;

  /// Whatever else came with the error: `retry_after`, `fields`, `balance`.
  final Json data;

  /// The server was not reached at all.
  bool get unreachable => code == offline || code == timeout;

  int? get retryAfter => data.wholeOrNull('retry_after');

  @override
  String toString() => 'ApiFailure($status $code: $message)';
}
