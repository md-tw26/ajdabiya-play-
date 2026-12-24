import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:ajdabiya_play/core/net/api_client.dart';
import 'package:ajdabiya_play/core/net/api_failure.dart';
import 'package:ajdabiya_play/core/net/json.dart';
import 'package:flutter/foundation.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

/// Something the server said over the live connection.
class LiveEvent {
  const LiveEvent(this.type, this.data);

  /// "changed" (see [topic]), "message", "receipt", "typing", "presence" …
  /// or "back": the connection returned after a break, so anything may have
  /// changed.
  final String type;
  final Json data;

  /// For "changed": what to read again. It never carries the data itself.
  String get topic => type == 'changed' ? data.text('topic') : '';

  String get id => data.text('id');
}

/// The open line to the server, for things that must appear by themselves:
/// messages, typing, a slot someone else just booked.
///
/// It says who is calling in its first message, answers every 30 seconds, and
/// calls back after a break, waiting a little longer each time.
class LiveConnection {
  LiveConnection(this._api);

  static const Duration _beat = Duration(seconds: 30);

  final ApiClient _api;
  final StreamController<LiveEvent> _events = StreamController<LiveEvent>.broadcast();

  Stream<LiveEvent> get events => _events.stream;

  /// Whether the line is open right now.
  final ValueNotifier<bool> open = ValueNotifier<bool>(false);

  WebSocketChannel? _channel;
  StreamSubscription<Object?>? _listening;
  Timer? _heart;
  Timer? _retry;
  DateTime _heard = DateTime.now();
  int _tries = 0;
  int _call = 0;
  bool _wanted = false;
  bool _wasOpen = false;

  /// Starts, or starts again as someone else after signing in or out.
  void start() {
    _wanted = true;
    _wasOpen = false;
    _tries = 0;
    unawaited(_connect());
  }

  void stop() {
    _wanted = false;
    _hangUp();
  }

  /// The app came back to the front: do not wait for the next try.
  void wake() {
    if (_wanted && !open.value) {
      _tries = 0;
      unawaited(_connect());
    }
  }

  void dispose() {
    stop();
    open.dispose();
    unawaited(_events.close());
  }

  void say(Json message) {
    if (open.value) {
      _channel?.sink.add(jsonEncode(message));
    }
  }

  Future<void> _connect() async {
    _hangUp();
    final int call = ++_call;
    bool current() => _wanted && call == _call;
    try {
      final String? key = await _api.accessKey();
      if (!current()) {
        return;
      }
      final WebSocketChannel channel = WebSocketChannel.connect(_api.address.socket);
      _channel = channel;
      await channel.ready.timeout(const Duration(seconds: 10));
      if (!current()) {
        unawaited(channel.sink.close());
        return;
      }
      _listening = channel.stream.listen(
        (Object? data) => _hear(call, data),
        onDone: () => _broken(call),
        onError: (Object _) => _broken(call),
        cancelOnError: true,
      );
      channel.sink.add(jsonEncode(<String, String>{'type': 'hello', 'access': ?key}));
    } on ApiFailure {
      _broken(call); // No key: signed out (which stops this) or offline.
    } on Object catch (problem) {
      debugPrint('live connection: $problem');
      _broken(call);
    }
  }

  void _hear(int call, Object? data) {
    if (call != _call || data is! String) {
      return;
    }
    _heard = DateTime.now();
    final Json? j = asJson(jsonDecode(data));
    if (j == null) {
      return;
    }
    switch (j.text('type')) {
      case 'pong':
        break;
      case 'ready':
        _tries = 0;
        open.value = true;
        _heart = Timer.periodic(_beat, (_) => _checkPulse(call));
        if (_wasOpen) {
          _events.add(const LiveEvent('back', <String, dynamic>{}));
        }
        _wasOpen = true;
      case final String type:
        _events.add(LiveEvent(type, j));
    }
  }

  /// Phones often lose a connection without being told.
  void _checkPulse(int call) {
    if (DateTime.now().difference(_heard) > _beat * 2.5) {
      _broken(call);
    } else {
      say(const <String, dynamic>{'type': 'ping'});
    }
  }

  void _broken(int call) {
    if (call != _call) {
      return;
    }
    _hangUp();
    if (!_wanted) {
      return;
    }
    final int seconds = math.min(30, 1 << math.min(_tries++, 5));
    final int jitter = math.Random().nextInt(700);
    _retry = Timer(Duration(seconds: seconds, milliseconds: jitter), () => unawaited(_connect()));
  }

  void _hangUp() {
    _call++;
    _retry?.cancel();
    _heart?.cancel();
    unawaited(_listening?.cancel());
    _listening = null;
    unawaited(_channel?.sink.close().catchError((Object _) => null));
    _channel = null;
    if (open.value) {
      open.value = false;
    }
  }
}
