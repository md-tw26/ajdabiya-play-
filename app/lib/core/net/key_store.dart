import 'dart:convert';

import 'package:ajdabiya_play/core/net/json.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// The two keys of a signed-in phone. The access key opens every request and
/// lasts a quarter of an hour; the refresh key gets a new pair.
class SessionKeys {
  const SessionKeys({required this.access, required this.refresh, required this.accessEnds});

  factory SessionKeys.fromJson(Json j) => SessionKeys(
    access: j.text('access'),
    refresh: j.text('refresh'),
    accessEnds: DateTime.now().add(Duration(seconds: j.whole('expires_in'))),
  );

  final String access;
  final String refresh;

  /// On the phone's own clock.
  final DateTime accessEnds;

  bool get endsSoon => accessEnds.isBefore(DateTime.now().add(const Duration(seconds: 45)));
}

/// Keeps the keys in the phone's protected storage (Keystore on Android,
/// Keychain on iOS). Nothing else of the account is stored on the phone.
abstract class KeyStore {
  Future<SessionKeys?> read();
  Future<void> write(SessionKeys keys);
  Future<void> clear();
}

class SecureKeyStore implements KeyStore {
  const SecureKeyStore();

  static const String _name = 'session';
  static const FlutterSecureStorage _storage = FlutterSecureStorage();

  @override
  Future<SessionKeys?> read() async {
    try {
      final String? saved = await _storage.read(key: _name);
      final Json? j = saved == null ? null : asJson(jsonDecode(saved));
      if (j == null || j.text('refresh').isEmpty) {
        return null;
      }
      return SessionKeys(
        access: j.text('access'),
        refresh: j.text('refresh'),
        accessEnds: DateTime.fromMillisecondsSinceEpoch(j.whole('ends')),
      );
    } on Object catch (problem) {
      // A damaged or unreadable store means signing in again, not a crash.
      debugPrint('key store: $problem');
      return null;
    }
  }

  @override
  Future<void> write(SessionKeys keys) => _quietly(
    () => _storage.write(
      key: _name,
      value: jsonEncode(<String, Object>{
        'access': keys.access,
        'refresh': keys.refresh,
        'ends': keys.accessEnds.millisecondsSinceEpoch,
      }),
    ),
  );

  @override
  Future<void> clear() => _quietly(() => _storage.delete(key: _name));

  /// Without a protected store (a browser on a plain http address) the person
  /// stays signed in until the app closes.
  Future<void> _quietly(Future<void> Function() work) async {
    try {
      await work();
    } on Object catch (problem) {
      debugPrint('key store: $problem');
    }
  }
}
