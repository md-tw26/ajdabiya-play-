import 'dart:async';

import 'package:ajdabiya_play/core/net/api_client.dart';
import 'package:ajdabiya_play/core/net/api_failure.dart';
import 'package:ajdabiya_play/core/net/json.dart';
import 'package:ajdabiya_play/core/net/live_connection.dart';
import 'package:ajdabiya_play/state/directory.dart';
import 'package:flutter/foundation.dart';

/// What every controller stands on: the server, the live line, and the people,
/// teams and pitches that every screen shares.
///
/// Answers go through [get], [post] and the others so that the profiles that
/// come along with them land in the [directory] before the controller reads
/// its own part.
class AppCore {
  AppCore({required this.api, required this.live, required this.directory});

  final ApiClient api;
  final LiveConnection live;
  final Directory directory;

  /// The signed-in person; empty for a guest. Set by the auth controller.
  String myId = '';

  final StreamController<ApiFailure> _problems = StreamController<ApiFailure>.broadcast();

  /// Problems no screen is waiting for (a like that did not arrive). The app
  /// shows them as a toast.
  Stream<ApiFailure> get problems => _problems.stream;

  void report(Object problem) {
    if (problem is ApiFailure) {
      _problems.add(problem);
    } else {
      // A bug, not a connection problem: keep it visible while developing.
      FlutterError.reportError(FlutterErrorDetails(exception: problem, library: 'ajdabiya_play state'));
    }
  }

  Future<Json> get(String path, [Map<String, Object?> query = const <String, Object?>{}]) async =>
      _keep(await api.get(path, query));

  Future<Json> post(String path, [Object? body]) async => _keep(await api.post(path, body));

  Future<Json> put(String path, [Object? body]) async => _keep(await api.put(path, body));

  Future<Json> patch(String path, Object body) async => _keep(await api.patch(path, body));

  Future<Json> delete(String path, [Object? body]) async => _keep(await api.delete(path, body));

  /// Sends a picture or a clip and gives back its id, to attach to a post, a
  /// message or a profile.
  Future<String> upload(OutgoingFile file, {void Function(double part)? onProgress}) async {
    final Json answer = await api.upload(
      '/uploads/',
      file.bytes,
      name: file.name,
      fields: <String, String>{
        if (file.isVideo) 'kind': 'video',
        if (file.seconds > 0) 'seconds': '${file.seconds}',
      },
      onProgress: onProgress,
    );
    return answer.object('upload')?.text('id') ?? '';
  }

  Json _keep(Json answer) {
    directory.absorb(answer.object('included'));
    return answer;
  }

  void dispose() => unawaited(_problems.close());
}

/// A file picked on the phone, on its way to the server.
class OutgoingFile {
  const OutgoingFile({required this.name, required this.bytes, this.isVideo = false, this.seconds = 0});

  final String name;
  final Uint8List bytes;
  final bool isVideo;
  final int seconds;
}

/// How something that comes from the server is doing: on its way, here, or not
/// reachable. A screen shows a skeleton, its content, or a way to try again.
class Load {
  /// The first answer has arrived.
  bool ready = false;
  bool busy = false;
  ApiFailure? failure;

  Future<void>? _running;

  /// Nothing to show yet and nothing went wrong.
  bool get waiting => !ready && failure == null;

  /// Runs [work] and keeps the outcome. Asking again while it runs waits for
  /// the same answer. [changed] redraws the screens.
  Future<void> run(Future<void> Function() work, VoidCallback changed) =>
      _running ??= _run(work, changed).whenComplete(() => _running = null);

  Future<void> _run(Future<void> Function() work, VoidCallback changed) async {
    busy = true;
    try {
      await work();
      ready = true;
      failure = null;
    } on ApiFailure catch (problem) {
      failure = problem;
    } finally {
      busy = false;
      changed();
    }
  }

  void reset() {
    ready = false;
    failure = null;
  }
}

/// A list that arrives page by page, newest first.
class Paged<T> extends Load {
  Paged(this.path, [this.query = const <String, Object?>{}]);

  final String path;
  final Map<String, Object?> query;
  final List<T> items = <T>[];

  /// Where the next page starts; null at the end.
  String? next;
  bool busyMore = false;

  bool get hasMore => next != null;
}

/// Asks for something again when the server says it changed, at most once
/// every [every], however many changes arrive.
class Refresher {
  Refresher(this._work, {this.every = const Duration(milliseconds: 600)});

  final Future<void> Function() _work;
  final Duration every;
  Timer? _timer;

  void poke() => _timer ??= Timer(every, () {
    _timer = null;
    unawaited(_work());
  });

  void dispose() => _timer?.cancel();
}
