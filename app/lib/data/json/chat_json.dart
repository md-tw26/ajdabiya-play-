import 'package:ajdabiya_play/core/net/json.dart';
import 'package:ajdabiya_play/data/json/people_json.dart';
import 'package:ajdabiya_play/data/models/chat_models.dart';

ChatMessage messageFromJson(Json j) {
  final Json reactions = j.object('reactions') ?? const <String, dynamic>{};
  return ChatMessage(
    id: j.text('id'),
    senderId: j.text('sender_id'),
    kind: j.named('kind', MessageKind.values, MessageKind.text),
    at: j.time('at'),
    text: j.text('text'),
    textEn: j.text('text_en'),
    status: MessageStatus.sent,
    replyToId: j.textOrNull('reply_to'),
    refId: j.textOrNull('ref'),
    media: mediaFromJson(j.object('media')),
    clientId: j.text('client_id'),
    deleted: j.flag('deleted'),
    reactions: <String, List<String>>{
      for (final String emoji in reactions.keys)
        if (reactions.texts(emoji).isNotEmpty) emoji: reactions.texts(emoji),
    },
  );
}

ChatThread threadFromJson(Json j) {
  final Json? last = j.object('last');
  return ChatThread(
    id: j.text('id'),
    kind: j.named('kind', ChatKind.values, ChatKind.direct),
    title: j.biOrNull('title'),
    refId: j.textOrNull('ref'),
    people: <ChatPerson>[
      for (final Json p in j.objects('people'))
        ChatPerson(userId: p.text('user_id'), readTo: p.text('read_to'), deliveredTo: p.text('delivered_to')),
    ],
    latest: last == null ? null : messageFromJson(last),
    unread: j.whole('unread'),
    muted: j.flag('muted'),
    pinned: j.flag('pinned'),
    isRequest: j.flag('request'),
  );
}
