import 'dart:async';

import 'package:ajdabiya_play/core/net/api_failure.dart';
import 'package:ajdabiya_play/core/net/json.dart';
import 'package:ajdabiya_play/core/net/key_store.dart';
import 'package:ajdabiya_play/core/net/server_address.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

/// Every request to the server goes through here.
///
/// It adds the access key, gets a new one when it ends (once, however many
/// requests are waiting for it), and turns every problem into an
/// [ApiFailure], so the rest of the app never sees HTTP.
class ApiClient {
  ApiClient({required this.address, required this.store, Dio? dio}) : _dio = dio ?? Dio() {
    _dio.options = BaseOptions(
      // Statuses are read below, together with the server's own error code.
      validateStatus: (int? status) => true,
      responseType: ResponseType.json,
      headers: <String, String>{'Accept': 'application/json'},
    );
  }

  final ServerAddress address;
  final KeyStore store;
  final Dio _dio;

  SessionKeys? _keys;
  Future<void>? _refreshing;
  DateTime? _answered;

  /// A free host puts a quiet server to sleep, and waking it takes about a
  /// minute. So the first question after a pause gets more time.
  Duration get _patience {
    final DateTime? last = _answered;
    final bool awake = last != null && DateTime.now().difference(last) < const Duration(minutes: 10);
    return Duration(seconds: awake ? 25 : 90);
  }

  /// Called when the server no longer accepts this phone's session.
  VoidCallback? onSignedOut;

  /// True after a request got through, false after one did not.
  final ValueNotifier<bool> reachable = ValueNotifier<bool>(true);

  bool get hasSession => _keys != null;

  // --------------------------------------------------------------- session --

  Future<bool> restore() async {
    _keys = await store.read();
    return _keys != null;
  }

  Future<void> begin(SessionKeys keys) async {
    _keys = keys;
    await store.write(keys);
  }

  Future<void> forget() async {
    _keys = null;
    await store.clear();
  }

  /// A key that is good for at least a little while, for the live connection.
  Future<String?> accessKey() async {
    if (_keys?.endsSoon ?? false) {
      await _refresh();
    }
    return _keys?.access;
  }

  Future<void> _refresh() => _refreshing ??= _trade().whenComplete(() => _refreshing = null);

  Future<void> _trade() async {
    final SessionKeys? old = _keys;
    if (old == null) {
      return;
    }
    final Response<Object?> r = await _send('POST', '/auth/refresh/', <String, String>{
      'refresh': old.refresh,
    }, keyed: false);
    final int status = r.statusCode ?? 0;
    if (_keys != old) {
      return; // Signed out, or in as someone else, while this was on its way.
    }
    if (status == 200) {
      await begin(SessionKeys.fromJson(asJson(r.data)?.object('keys') ?? const <String, dynamic>{}));
      return;
    }
    final ApiFailure problem = ApiFailure.fromAnswer(status, r.data);
    if (status == 401 || status == 403) {
      await forget();
      onSignedOut?.call();
    }
    throw problem;
  }

  // -------------------------------------------------------------- requests --

  Future<Json> get(String path, [Map<String, Object?> query = const <String, Object?>{}]) =>
      _ask('GET', path, null, query);

  Future<Json> post(String path, [Object? body]) => _ask('POST', path, body ?? const <String, Object?>{});

  Future<Json> put(String path, [Object? body]) => _ask('PUT', path, body ?? const <String, Object?>{});

  Future<Json> patch(String path, Object body) => _ask('PATCH', path, body);

  Future<Json> delete(String path, [Object? body]) => _ask('DELETE', path, body);

  /// Sends a file, with [onProgress] from 0 to 1.
  Future<Json> upload(
    String path,
    Uint8List bytes, {
    required String name,
    Map<String, String> fields = const <String, String>{},
    void Function(double part)? onProgress,
  }) => _ask(
    'POST',
    path,
    // Built again for each try: a form can be sent only once.
    () =>
        FormData.fromMap(<String, Object>{...fields, 'file': MultipartFile.fromBytes(bytes, filename: name)}),
    const <String, Object?>{},
    onProgress,
  );

  Future<Json> _ask(
    String method,
    String path,
    Object? body, [
    Map<String, Object?> query = const <String, Object?>{},
    void Function(double part)? onProgress,
  ]) async {
    if (_keys?.endsSoon ?? false) {
      await _refresh();
    }
    final String? used = _keys?.access;
    Response<Object?> r = await _send(method, path, body, query: query, onProgress: onProgress);
    if (used != null && r.statusCode == 401 && ApiFailure.fromAnswer(401, r.data).code == 'access_expired') {
      // Another request may have fetched the new key in the meantime.
      if (_keys?.access == used) {
        await _refresh();
      }
      r = await _send(method, path, body, query: query, onProgress: onProgress);
    }
    final int status = r.statusCode ?? 0;
    if (status >= 200 && status < 300) {
      return asJson(r.data) ?? const <String, dynamic>{};
    }
    throw ApiFailure.fromAnswer(status, r.data);
  }

  Future<Response<Object?>> _send(
    String method,
    String path,
    Object? body, {
    Map<String, Object?> query = const <String, Object?>{},
    void Function(double part)? onProgress,
    bool keyed = true,
  }) async {
    final String? key = keyed ? _keys?.access : null;
    final Object? data = body is Object Function() ? body() : body;
    // A guess is right at once or not at all, so do not wait long for it. (In a
    // browser this limit would count until the answer, so it is left out.)
    _dio.options
      ..connectTimeout = kIsWeb ? null : Duration(seconds: address.guessed ? 3 : 10)
      ..receiveTimeout = _patience;
    try {
      final Response<Object?> r = await _dio.request<Object?>(
        '${address.base}/api/v1$path',
        data: data,
        queryParameters: <String, Object?>{
          for (final MapEntry<String, Object?> e in query.entries)
            if (e.value != null) e.key: e.value,
        },
        onSendProgress: onProgress == null
            ? null
            : (int sent, int total) => onProgress(total <= 0 ? 0 : sent / total),
        options: Options(
          method: method,
          sendTimeout: data is FormData ? const Duration(minutes: 5) : null,
          receiveTimeout: data is FormData ? const Duration(minutes: 2) : null,
          headers: key == null ? null : <String, String>{'Authorization': 'Bearer $key'},
        ),
      );
      reachable.value = true;
      _answered = DateTime.now();
      return r;
    } on DioException catch (problem) {
      reachable.value = false;
      throw ApiFailure(switch (problem.type) {
        DioExceptionType.connectionTimeout ||
        DioExceptionType.sendTimeout ||
        DioExceptionType.receiveTimeout => ApiFailure.timeout,
        _ => ApiFailure.offline,
      }, message: problem.message ?? '');
    }
  }
}
