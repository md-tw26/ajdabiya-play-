// Pure rules for laying out a conversation. No Flutter in here, so they run
// (and are tested) as plain Dart.

import 'package:ajdabiya_play/data/models/chat_models.dart';

/// Messages from one person that are this close together read as one block:
/// the name, the picture and the tail are drawn once for the block.
const Duration kRunGap = Duration(minutes: 5);

/// One line of a conversation, oldest first: a day heading or a message.
sealed class ChatRow {
  const ChatRow();
}

class DayRow extends ChatRow {
  const DayRow(this.day);

  /// Midnight of the day the following messages were sent.
  final DateTime day;
}

class MessageRow extends ChatRow {
  const MessageRow(this.message, {required this.firstInRun, required this.lastInRun});

  final ChatMessage message;
  final bool firstInRun;
  final bool lastInRun;
}

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

bool _sameRun(ChatMessage a, ChatMessage b) =>
    a.senderId == b.senderId &&
    a.kind != MessageKind.system &&
    b.kind != MessageKind.system &&
    _day(a.at) == _day(b.at) &&
    b.at.difference(a.at) < kRunGap;

/// [messages] in the order they were sent, with a heading wherever the day
/// changes and each message told whether it opens or closes a block.
List<ChatRow> chatRows(List<ChatMessage> messages) {
  final List<ChatRow> rows = <ChatRow>[];
  DateTime? day;
  for (int i = 0; i < messages.length; i++) {
    final ChatMessage m = messages[i];
    final DateTime d = _day(m.at);
    if (day != d) {
      rows.add(DayRow(d));
      day = d;
    }
    final ChatMessage? prev = i > 0 ? messages[i - 1] : null;
    final ChatMessage? next = i + 1 < messages.length ? messages[i + 1] : null;
    rows.add(
      MessageRow(
        m,
        firstInRun: prev == null || !_sameRun(prev, m),
        lastInRun: next == null || !_sameRun(m, next),
      ),
    );
  }
  return rows;
}
