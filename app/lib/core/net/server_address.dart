import 'package:ajdabiya_play/core/net/address_text.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Where the server is.
///
/// A published app is built with its address:
/// `flutter build apk --dart-define=API_URL=https://api.example.ly`.
///
/// While developing nothing is needed: the app looks for the server on the
/// same computer. On a real phone, type the computer's address once in the
/// "server address" sheet (it opens from the sign-in and connection screens).
class ServerAddress {
  static const String _built = String.fromEnvironment('API_URL');
  static const String _saved = 'server_address';

  String _base = tidyAddress(_built.isEmpty ? _nearby() : _built);

  /// Without a slash at the end: `http://127.0.0.1:8000`.
  String get base => _base;

  Uri get socket {
    final Uri http = Uri.parse(_base);
    return http.replace(scheme: http.scheme == 'https' ? 'wss' : 'ws', path: '${http.path}/ws/');
  }

  /// Only apps built without an address let people type one.
  bool get editable => _built.isEmpty;

  static String _nearby() {
    if (kIsWeb) {
      final String host = Uri.base.host;
      return 'http://${host.isEmpty ? '127.0.0.1' : host}:8000';
    }
    // The Android emulator sees the computer it runs on at this address.
    return defaultTargetPlatform == TargetPlatform.android ? 'http://10.0.2.2:8000' : 'http://127.0.0.1:8000';
  }

  Future<void> load(SharedPreferences store) async {
    final String? typed = editable ? store.getString(_saved) : null;
    if (typed != null && typed.isNotEmpty) {
      _base = typed;
    }
  }

  Future<void> change(SharedPreferences store, String address) async {
    _base = address;
    await store.setString(_saved, address);
  }
}
