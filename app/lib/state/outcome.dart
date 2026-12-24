import 'package:ajdabiya_play/core/net/api_failure.dart';

/// How something the person asked for ended: with a value, or with the reason
/// it did not work. Screens check [ok] and show `failureText(context, …)`.
class Outcome<T> {
  const Outcome.ok(T this.value) : failure = null;
  const Outcome.fail(ApiFailure this.failure) : value = null;

  final T? value;
  final ApiFailure? failure;

  bool get ok => failure == null;

  /// The server's word for the problem, or empty.
  String get code => failure?.code ?? '';
}

/// Runs [work] and turns a refused or lost request into an [Outcome].
Future<Outcome<T>> attempt<T>(Future<T> Function() work) async {
  try {
    return Outcome<T>.ok(await work());
  } on ApiFailure catch (problem) {
    return Outcome<T>.fail(problem);
  }
}
