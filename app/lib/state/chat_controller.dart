import 'dart:async';
import 'dart:math' as math;

import 'package:ajdabiya_play/core/net/json.dart';
import 'package:ajdabiya_play/core/net/live_connection.dart';
import 'package:ajdabiya_play/core/util/bi.dart';
import 'package:ajdabiya_play/core/util/libya_time.dart';
import 'package:ajdabiya_play/data/json/chat_json.dart';
import 'package:ajdabiya_play/data/logic/search_rules.dart';
import 'package:ajdabiya_play/data/models/chat_models.dart';
import 'package:ajdabiya_play/data/models/user_models.dart';
import 'package:ajdabiya_play/state/app_core.dart';
import 'package:ajdabiya_play/state/outcome.dart';
import 'package:flutter/foundation.dart';

enum InboxFilter { all, unread, direct, groups, requests }

/// My conversations. New messages, reading marks, "is typing" and who is
/// online arrive over the live connection; everything else is asked for.
///
/// A message I send appears at once with a clock. If it does not get through
/// it stays, marked, with a way to try again. It carries an id made here, so
/// the server never writes the same message twice.
class ChatController extends ChangeNotifier {
  ChatController(this._core) {
    _hearing = _core.live.events.listen(_hear);
  }

  final AppCore _core;
  late final StreamSubscription<LiveEvent> _hearing;
  late final Refresher _again = Refresher(loadInbox);

  final Load inboxLoad = Load();
  final Map<String, ChatThread> _threads = <String, ChatThread>{};
  final Map<String, bool> _online = <String, bool>{};
  final Map<String, Timer> _typingEnds = <String, Timer>{};
  final Map<String, OutgoingFile> _unsent = <String, OutgoingFile>{};
  final math.Random _random = math.Random.secure();
  String? _openId;

  @override
  void dispose() {
    unawaited(_hearing.cancel());
    _again.dispose();
    for (final Timer t in _typingEnds.values) {
      t.cancel();
    }
    super.dispose();
  }

  void reset() {
    _threads.clear();
    _online.clear();
    _unsent.clear();
    _openId = null;
    inboxLoad.reset();
    notifyListeners();
  }

  // ------------------------------------------------------------- listening --

  void _hear(LiveEvent event) {
    final ChatThread? t = _threads[event.data.text('thread_id')];
    switch (event.type) {
      case 'message':
        unawaited(attempt(() => _arrived(event)));
      case 'message_changed' when t != null && t.opened:
        unawaited(attempt(() => _reread(t, event.data.text('message_id'))));
      case 'message_changed':
        _again.poke();
      case 'receipt' when t != null:
        _receipt(t, event.data);
      case 'typing' when t != null:
        _typing(t, event.data);
      case 'presence':
        _online[event.data.text('user_id')] = event.data.flag('online');
        notifyListeners();
      case 'back':
        _again.poke();
        if (_threads[_openId] case final ChatThread open) {
          unawaited(attempt(() => _catchUp(open)));
        }
      case _ when event.topic == 'threads':
        _again.poke();
    }
  }

  Future<void> _arrived(LiveEvent event) async {
    final ChatThread? t = _threads[event.data.text('thread_id')];
    if (t == null) {
      _again.poke(); // The first message of a new conversation.
      return;
    }
    final Json answer = await _core.get('/messages/${event.data.text('message_id')}/');
    final ChatMessage m = messageFromJson(answer.object('message') ?? const <String, dynamic>{});
    for (final ChatPerson p in t.people) {
      if (event.data.texts('delivered_to').contains(p.userId) && p.deliveredTo.compareTo(m.id) < 0) {
        p.deliveredTo = m.id;
      }
    }
    _stopTyping(t, m.senderId);
    _insert(t, m);
    if (m.senderId.isNotEmpty && m.senderId != _core.myId) {
      if (_openId == t.id) {
        unawaited(markRead(t.id, force: true));
      } else {
        t.unread += 1;
      }
    }
    notifyListeners();
  }

  /// Puts a message in its place, or over the copy that was waiting for it.
  void _insert(ChatThread t, ChatMessage m) {
    if (t.latest == null || t.latest!.id.compareTo(m.id) <= 0) {
      t.latest = m;
    }
    if (!t.opened) {
      return;
    }
    final int same = t.messages.indexWhere(
      (ChatMessage x) => x.id == m.id || (m.clientId.isNotEmpty && x.clientId == m.clientId),
    );
    if (same >= 0) {
      t.messages[same] = m;
    } else {
      t.messages.add(m);
    }
    _sort(t);
    _tick(t);
  }

  /// Messages on their way stay at the end.
  static void _sort(ChatThread t) => t.messages.sort((ChatMessage a, ChatMessage b) {
    final bool aLocal = a.id.isEmpty;
    final bool bLocal = b.id.isEmpty;
    if (aLocal || bLocal) {
      return aLocal && bLocal ? a.at.compareTo(b.at) : (aLocal ? 1 : -1);
    }
    return a.id.compareTo(b.id);
  });

  /// One, two or blue ticks: from how far the others have got.
  void _tick(ChatThread t) {
    final List<ChatPerson> others = t.people.where((ChatPerson p) => p.userId != _core.myId).toList();
    for (final ChatMessage m in <ChatMessage>[...t.messages, ?t.latest]) {
      if (m.senderId != _core.myId || m.id.isEmpty || others.isEmpty) {
        continue;
      }
      if (others.every((ChatPerson p) => p.readTo.compareTo(m.id) >= 0)) {
        m.status = MessageStatus.read;
      } else if (others.every((ChatPerson p) => p.deliveredTo.compareTo(m.id) >= 0)) {
        m.status = MessageStatus.delivered;
      } else {
        m.status = MessageStatus.sent;
      }
    }
  }

  void _receipt(ChatThread t, Json data) {
    for (final ChatPerson p in t.people) {
      if (p.userId == data.text('user_id')) {
        if (data.text('read_to').compareTo(p.readTo) > 0) {
          p.readTo = data.text('read_to');
        }
        if (data.text('delivered_to').compareTo(p.deliveredTo) > 0) {
          p.deliveredTo = data.text('delivered_to');
        }
      }
    }
    if (data.text('user_id') == _core.myId) {
      t.unread = 0; // I read it on another device.
    }
    _tick(t);
    notifyListeners();
  }

  void _typing(ChatThread t, Json data) {
    final String who = data.text('user_id');
    if (who == _core.myId) {
      return;
    }
    if (!data.flag('on')) {
      _stopTyping(t, who);
    } else {
      t
        ..typing = true
        ..typingBy = who;
      // In case the "stopped" never arrives.
      _typingEnds.remove(t.id)?.cancel();
      _typingEnds[t.id] = Timer(const Duration(seconds: 8), () => _stopTyping(t, who));
    }
    notifyListeners();
  }

  void _stopTyping(ChatThread t, String who) {
    if (t.typingBy == who) {
      _typingEnds.remove(t.id)?.cancel();
      t
        ..typing = false
        ..typingBy = null;
      notifyListeners();
    }
  }

  // ----------------------------------------------------------------- lists --

  Future<void> loadInbox() async {
    if (_core.myId.isEmpty) {
      return;
    }
    await inboxLoad.run(() async {
      final Json answer = await _core.get('/threads/');
      final Set<String> seen = <String>{};
      for (final Json j in answer.objects('threads')) {
        final ChatThread fresh = threadFromJson(j);
        seen.add(fresh.id);
        _merge(fresh);
      }
      _threads.removeWhere((String id, ChatThread t) => !seen.contains(id) && id != _openId);
    }, notifyListeners);
  }

  /// Keeps what was already read of a conversation when its line in the list
  /// is refreshed.
  ChatThread _merge(ChatThread fresh) {
    final ChatThread? known = _threads[fresh.id];
    if (known == null) {
      _tick(fresh);
      return _threads[fresh.id] = fresh;
    }
    known
      ..people = fresh.people
      ..unread = _openId == known.id ? 0 : fresh.unread
      ..muted = fresh.muted
      ..pinned = fresh.pinned
      ..isRequest = fresh.isRequest;
    if (fresh.latest == null) {
      known.latest = null;
    } else {
      _insert(known, fresh.latest!);
    }
    _tick(known);
    return known;
  }

  bool isOnline(String userId) => _online[userId] ?? _core.directory.find(userId)?.online ?? false;

  ChatThread? thread(String id) => _threads[id];

  /// The conversation of a team or a match.
  ChatThread? threadFor(String refId) =>
      _threads.values.where((ChatThread t) => t.refId == refId).firstOrNull;

  /// The other person in a one-to-one thread.
  String? otherId(ChatThread t) {
    if (t.kind != ChatKind.direct && t.kind != ChatKind.system) {
      return null;
    }
    return t.participants.where((String id) => id != _core.myId).firstOrNull;
  }

  /// The name a thread shows: the other person's for a direct chat.
  String titleOf(ChatThread t, {required bool arabic}) {
    final Bi? title = t.title;
    if (title != null) {
      return title.pick(arabic: arabic);
    }
    final String? other = otherId(t);
    return other == null ? '' : _core.directory.user(other).displayName(arabic: arabic);
  }

  List<ChatThread> inbox({InboxFilter filter = InboxFilter.all, String query = ''}) {
    final List<String> tokens = queryTokens(query);
    return _threads.values.where((ChatThread t) {
      if (t.last == null || t.isRequest != (filter == InboxFilter.requests)) {
        return false;
      }
      final bool fits = switch (filter) {
        InboxFilter.unread => t.unread > 0,
        InboxFilter.direct => t.kind == ChatKind.direct || t.kind == ChatKind.system,
        InboxFilter.groups => t.kind == ChatKind.team || t.kind == ChatKind.match,
        InboxFilter.all || InboxFilter.requests => true,
      };
      return fits &&
          (tokens.isEmpty ||
              matchScore(tokens, <String>[
                    titleOf(t, arabic: true),
                    titleOf(t, arabic: false),
                    t.last?.text ?? '',
                  ]) >
                  0);
    }).toList()..sort((ChatThread a, ChatThread b) {
      if (a.pinned != b.pinned) {
        return a.pinned ? -1 : 1;
      }
      return b.lastAt.compareTo(a.lastAt);
    });
  }

  /// Messages waiting in real conversations (not requests, not muted).
  int get unreadCount => _threads.values
      .where((ChatThread t) => !t.isRequest && !t.muted)
      .fold<int>(0, (int sum, ChatThread t) => sum + t.unread);

  int get requestCount => _threads.values.where((ChatThread t) => t.isRequest && t.last != null).length;

  /// People I talk to who are online right now, for the strip at the top.
  List<UserProfile> get activeNow {
    final Map<String, UserProfile> out = <String, UserProfile>{};
    for (final ChatThread t in inbox(filter: InboxFilter.direct)) {
      final String? other = otherId(t);
      if (other != null && t.kind == ChatKind.direct && isOnline(other)) {
        out[other] = _core.directory.user(other);
      }
    }
    return out.values.toList();
  }

  // --------------------------------------------------------------- opening --

  /// The open conversation: its messages count as read as they arrive.
  void setOpen(String threadId) {
    _openId = threadId;
    unawaited(markRead(threadId));
    final ChatThread? t = _threads[threadId];
    if (t != null) {
      unawaited(attempt(() => _catchUp(t)).then(_reportIf));
    }
  }

  void _reportIf(Outcome<Object?> r) {
    if (!r.ok) {
      _core.report(r.failure!);
    }
  }

  /// Forgets the open conversation, but only if it is still [threadId]: a
  /// wide screen swaps one chat for another in a single frame, and the old
  /// one closes after the new one has opened.
  void closeThread(String threadId) {
    if (_openId == threadId) {
      _openId = null;
    }
  }

  /// Reads the newest messages of a conversation.
  Future<void> _catchUp(ChatThread t) async {
    if (t.loading) {
      return;
    }
    t.loading = true;
    notifyListeners();
    try {
      final Json answer = await _core.get('/threads/${t.id}/messages/');
      final List<ChatMessage> fresh = answer.objects('messages').map(messageFromJson).toList();
      if (!t.opened || fresh.isEmpty) {
        t.hasOlder = answer.flag('more');
      } else if (t.messages.isNotEmpty &&
          !fresh.any((ChatMessage m) => t.messages.any((ChatMessage x) => x.id == m.id))) {
        // More arrived than one page while away: start again from the end.
        t.messages.removeWhere((ChatMessage m) => m.id.isNotEmpty);
        t.hasOlder = answer.flag('more');
      }
      t.opened = true;
      for (final ChatMessage m in fresh) {
        _insert(t, m);
      }
    } finally {
      t.loading = false;
      notifyListeners();
    }
  }

  /// The page before the oldest message on the screen.
  Future<void> loadOlder(ChatThread t) async {
    if (t.loading || !t.hasOlder || t.messages.isEmpty) {
      return;
    }
    t.loading = true;
    notifyListeners();
    final Outcome<Json> r = await attempt(
      () => _core.get('/threads/${t.id}/messages/', <String, Object?>{'before': t.messages.first.id}),
    );
    t.loading = false;
    if (r.ok) {
      t.messages.insertAll(0, r.value!.objects('messages').map(messageFromJson).toList().reversed);
      t.hasOlder = r.value!.flag('more');
      _tick(t);
    } else {
      _core.report(r.failure!);
    }
    notifyListeners();
  }

  Future<void> markRead(String threadId, {bool force = false}) async {
    final ChatThread? t = _threads[threadId];
    if (t == null || (t.unread == 0 && !force)) {
      return;
    }
    t.unread = 0;
    notifyListeners();
    await attempt(() => _core.post('/threads/$threadId/read/'));
  }

  Future<Outcome<ChatThread>> _open(Future<Json> Function() ask) => attempt(() async {
    final Json answer = await ask();
    final ChatThread t = _merge(threadFromJson(answer.object('thread') ?? const <String, dynamic>{}));
    notifyListeners();
    return t;
  });

  /// The one-to-one thread with someone, started if there is none yet.
  Future<Outcome<ChatThread>> openDirect(String userId) =>
      _open(() => _core.post('/threads/direct/', <String, String>{'user_id': userId}));

  /// The conversation with the AjdabiyaPlay team.
  Future<Outcome<ChatThread>> openSupport() => _open(() => _core.post('/threads/support/'));

  /// A conversation by its id, from a notification.
  Future<Outcome<ChatThread>> openThread(String id) => _open(() => _core.get('/threads/$id/'));

  // --------------------------------------------------------------- sending --

  String _newId() =>
      List<String>.generate(16, (_) => _random.nextInt(256).toRadixString(16).padLeft(2, '0')).join();

  /// Tells the others that I am typing, or stopped.
  void typing(String threadId, {required bool on}) =>
      _core.live.say(<String, Object>{'type': 'typing', 'thread_id': threadId, 'on': on});

  /// Writes a message into the conversation and sends it.
  void send(
    String threadId, {
    String text = '',
    MessageKind kind = MessageKind.text,
    String? replyToId,
    String? refId,
    OutgoingFile? photo,
  }) {
    final ChatThread? t = _threads[threadId];
    if (t == null) {
      return;
    }
    final ChatMessage m = ChatMessage(
      id: '',
      senderId: _core.myId,
      kind: kind,
      at: clockNow(),
      text: text.trim(),
      status: MessageStatus.sending,
      replyToId: replyToId,
      refId: refId,
      clientId: _newId(),
    );
    if (photo != null) {
      _unsent[m.clientId] = photo;
    }
    t
      ..messages.add(m)
      ..isRequest = false;
    notifyListeners();
    unawaited(_deliver(t, m));
  }

  /// The photo of a message that is still on its way.
  OutgoingFile? photoOf(ChatMessage m) => _unsent[m.clientId];

  void retry(String threadId, ChatMessage m) {
    final ChatThread? t = _threads[threadId];
    if (t != null && m.status == MessageStatus.failed) {
      m.status = MessageStatus.sending;
      notifyListeners();
      unawaited(_deliver(t, m));
    }
  }

  /// Gives up on a message that did not get through.
  void discard(String threadId, ChatMessage m) {
    _threads[threadId]?.messages.remove(m);
    _unsent.remove(m.clientId);
    notifyListeners();
  }

  Future<void> _deliver(ChatThread t, ChatMessage m) async {
    final Outcome<void> r = await attempt(() async {
      final OutgoingFile? photo = _unsent[m.clientId];
      final String? mediaId = photo == null ? null : await _core.upload(photo);
      final Json answer = await _core.post('/threads/${t.id}/messages/', <String, Object?>{
        'kind': m.kind.name,
        'text': m.text,
        'reply_to': ?m.replyToId,
        'ref': m.refId ?? '',
        'media_id': ?mediaId,
        'client_id': m.clientId,
      });
      _unsent.remove(m.clientId);
      _insert(t, messageFromJson(answer.object('message') ?? const <String, dynamic>{}));
    });
    if (!r.ok) {
      m.status = MessageStatus.failed;
      _core.report(r.failure!);
    }
    notifyListeners();
  }

  // ------------------------------------------------- reacting and deleting --

  Future<void> _reread(ChatThread t, String messageId) async =>
      _replace(t, await _core.get('/messages/$messageId/'));

  void _replace(ChatThread t, Json answer) {
    final ChatMessage m = messageFromJson(answer.object('message') ?? const <String, dynamic>{});
    if (t.latest?.id == m.id) {
      t.latest = m;
    }
    if (t.messages.any((ChatMessage x) => x.id == m.id)) {
      _insert(t, m);
    }
    notifyListeners();
  }

  void toggleReaction(String threadId, String messageId, String emoji) {
    final ChatThread? t = _threads[threadId];
    if (t != null) {
      unawaited(
        attempt(() async {
          _replace(t, await _core.post('/messages/$messageId/reactions/', <String, String>{'emoji': emoji}));
        }).then(_reportIf),
      );
    }
  }

  void deleteMessage(String threadId, String messageId) {
    final ChatThread? t = _threads[threadId];
    if (t != null) {
      unawaited(
        attempt(() async => _replace(t, await _core.delete('/messages/$messageId/'))).then(_reportIf),
      );
    }
  }

  ChatMessage? messageById(ChatThread t, String id) =>
      t.messages.where((ChatMessage m) => m.id == id && id.isNotEmpty).firstOrNull;

  // ---------------------------------------------------------- thread state --

  Future<void> _change(String threadId, Json changes, void Function(ChatThread t) now) async {
    final ChatThread? t = _threads[threadId];
    if (t == null) {
      return;
    }
    now(t);
    notifyListeners();
    final Outcome<Json> r = await attempt(() => _core.patch('/threads/$threadId/', changes));
    if (!r.ok) {
      _core.report(r.failure!);
      _again.poke();
    }
  }

  void togglePin(String threadId) {
    final bool on = !(_threads[threadId]?.pinned ?? false);
    unawaited(_change(threadId, <String, dynamic>{'pinned': on}, (ChatThread t) => t.pinned = on));
  }

  void toggleMute(String threadId) {
    final bool on = !(_threads[threadId]?.muted ?? false);
    unawaited(_change(threadId, <String, dynamic>{'muted': on}, (ChatThread t) => t.muted = on));
  }

  void markUnread(String threadId) => unawaited(
    _change(threadId, const <String, dynamic>{
      'marked_unread': true,
    }, (ChatThread t) => t.unread = math.max(1, t.unread)),
  );

  void acceptRequest(String threadId) => unawaited(
    _change(threadId, const <String, dynamic>{'request': false}, (ChatThread t) => t.isRequest = false),
  );

  /// Clears a conversation from my list. The other side keeps theirs.
  void deleteThread(String threadId) {
    _threads.remove(threadId);
    notifyListeners();
    unawaited(attempt(() => _core.delete('/threads/$threadId/')).then(_reportIf));
  }
}
