import 'dart:async';

import 'package:ajdabiya_play/core/net/json.dart';
import 'package:ajdabiya_play/core/net/live_connection.dart';
import 'package:ajdabiya_play/data/json/misc_json.dart';
import 'package:ajdabiya_play/data/models/misc_models.dart';
import 'package:ajdabiya_play/state/app_core.dart';
import 'package:ajdabiya_play/state/outcome.dart';
import 'package:flutter/foundation.dart';

/// What happened around me. The server writes the notifications; the live
/// line says when there is a new one.
class NotificationController extends ChangeNotifier {
  NotificationController(this._core) {
    _hearing = _core.live.events.listen((LiveEvent event) {
      if (event.topic == 'notifications' || event.type == 'back') {
        _again.poke();
      }
    });
  }

  final AppCore _core;
  late final StreamSubscription<LiveEvent> _hearing;
  late final Refresher _again = Refresher(load);

  final Paged<AppNotification> list = Paged<AppNotification>('/notifications/');
  int unread = 0;

  /// Newest first.
  List<AppNotification> get items => list.items;

  @override
  void dispose() {
    unawaited(_hearing.cancel());
    _again.dispose();
    super.dispose();
  }

  void reset() {
    unread = 0;
    list
      ..reset()
      ..items.clear()
      ..next = null;
    notifyListeners();
  }

  Future<void> load() async {
    if (_core.myId.isEmpty) {
      return;
    }
    await list.run(() async {
      final Json answer = await _core.get(list.path);
      unread = answer.whole('unread');
      final List<AppNotification> fresh = answer.objects('notifications').map(notificationFromJson).toList();
      // Keep the older pages that were already read.
      final Set<String> known = fresh.map((AppNotification n) => n.id).toSet();
      final bool joined = list.items.any((AppNotification n) => known.contains(n.id));
      final List<AppNotification> older = joined
          ? list.items
                .where((AppNotification n) => fresh.isNotEmpty && n.id.compareTo(fresh.last.id) < 0)
                .toList()
          : const <AppNotification>[];
      list.items
        ..clear()
        ..addAll(fresh)
        ..addAll(older);
      if (!joined) {
        list.next = answer.textOrNull('next');
      }
    }, notifyListeners);
  }

  Future<void> more() async {
    if (!list.hasMore || list.busyMore || list.busy) {
      return;
    }
    list.busyMore = true;
    notifyListeners();
    final Outcome<Json> r = await attempt(() => _core.get(list.path, <String, Object?>{'cursor': list.next}));
    list.busyMore = false;
    if (r.ok) {
      final Set<String> known = items.map((AppNotification n) => n.id).toSet();
      items.addAll(
        r.value!
            .objects('notifications')
            .map(notificationFromJson)
            .where((AppNotification n) => !known.contains(n.id)),
      );
      list.next = r.value!.textOrNull('next');
    } else {
      _core.report(r.failure!);
    }
    notifyListeners();
  }

  void markRead(AppNotification n) {
    if (!n.read) {
      n.read = true;
      unread = unread > 0 ? unread - 1 : 0;
      notifyListeners();
      unawaited(
        attempt(
          () => _core.post('/notifications/read/', <String, Object>{
            'ids': <String>[n.id],
          }),
        ),
      );
    }
  }

  void markAllRead() {
    if (unread == 0) {
      return;
    }
    for (final AppNotification n in items) {
      n.read = true;
    }
    unread = 0;
    notifyListeners();
    unawaited(attempt(() => _core.post('/notifications/read/')));
  }

  /// The answer was given: Accept and Decline become the answer.
  void settle(AppNotification n, {required bool accepted}) {
    n.resolved = accepted;
    markRead(n);
    notifyListeners();
    _again.poke();
  }

  void remove(AppNotification n) {
    items.remove(n);
    if (!n.read && unread > 0) {
      unread -= 1;
    }
    notifyListeners();
    unawaited(attempt(() => _core.delete('/notifications/${n.id}/')));
  }
}
