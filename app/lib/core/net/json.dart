import 'package:ajdabiya_play/core/util/bi.dart';
import 'package:ajdabiya_play/core/util/libya_time.dart';

/// A JSON object from the server.
typedef Json = Map<String, dynamic>;

/// Reading the server's answers without surprises: a missing or odd value
/// becomes a sensible default instead of a crash, so an app that is one
/// version behind the server keeps working.
extension JsonRead on Json {
  String text(String key) {
    final Object? v = this[key];
    return v is String ? v : (v is num || v is bool ? '$v' : '');
  }

  /// Null when it is missing or empty.
  String? textOrNull(String key) {
    final String v = text(key);
    return v.isEmpty ? null : v;
  }

  int? wholeOrNull(String key) {
    final Object? v = this[key];
    return v is num ? v.round() : (v is String ? int.tryParse(v) : null);
  }

  int whole(String key) => wholeOrNull(key) ?? 0;

  double? realOrNull(String key) {
    final Object? v = this[key];
    return v is num ? v.toDouble() : (v is String ? double.tryParse(v) : null);
  }

  double real(String key) => realOrNull(key) ?? 0;

  bool flag(String key) => this[key] == true;

  /// A moment, on the clock of Libya (see `libya_time.dart`).
  DateTime? timeOrNull(String key) {
    final DateTime? at = DateTime.tryParse(text(key));
    return at == null ? null : libyaTime(at);
  }

  DateTime time(String key) => timeOrNull(key) ?? DateTime(2000);

  Json? object(String key) => asJson(this[key]);

  List<Json> objects(String key) {
    final Object? v = this[key];
    return v is List ? <Json>[for (final Object? row in v) ?asJson(row)] : const <Json>[];
  }

  List<String> texts(String key) {
    final Object? v = this[key];
    return v is List
        ? <String>[
            for (final Object? s in v)
              if (s is String) s,
          ]
        : const <String>[];
  }

  List<int> wholes(String key) {
    final Object? v = this[key];
    return v is List
        ? <int>[
            for (final Object? n in v)
              if (n is num) n.round(),
          ]
        : const <int>[];
  }

  /// Text in both languages: `{"ar": "…", "en": "…"}`.
  Bi bi(String key) => biOrNull(key) ?? const Bi('', '');

  Bi? biOrNull(String key) {
    final Json? v = object(key);
    if (v == null) {
      return null;
    }
    final String ar = v.text('ar');
    final String en = v.text('en');
    return Bi(ar.isEmpty ? en : ar, en.isEmpty ? ar : en);
  }

  /// One of an enum's values by its name. Unknown names (from a newer server)
  /// fall back.
  T named<T extends Enum>(String key, List<T> values, T fallback) {
    final String name = text(key);
    for (final T value in values) {
      if (value.name == name) {
        return value;
      }
    }
    return fallback;
  }
}

Json? asJson(Object? value) => value is Map ? value.cast<String, dynamic>() : null;
