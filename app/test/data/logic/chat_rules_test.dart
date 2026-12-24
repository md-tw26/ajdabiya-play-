import 'package:ajdabiya_play/data/logic/chat_rules.dart';
import 'package:ajdabiya_play/data/models/chat_models.dart';
import 'package:flutter_test/flutter_test.dart';

ChatMessage _m(String id, String from, DateTime at, {MessageKind kind = MessageKind.text}) =>
    ChatMessage(id: id, senderId: from, kind: kind, at: at, text: id);

void main() {
  final DateTime noon = DateTime(2026, 11, 14, 12);

  group('chatRows', () {
    test('an empty chat has no rows', () {
      expect(chatRows(<ChatMessage>[]).length, 0);
    });

    test('starts with a day heading', () {
      final List<ChatRow> rows = chatRows(<ChatMessage>[_m('a', 'x', noon)]);
      expect(rows.length, 2);
      expect(rows.first is DayRow, true);
      expect((rows.first as DayRow).day, DateTime(2026, 11, 14));
    });

    test('messages close together from one sender form one run', () {
      final List<ChatRow> rows = chatRows(<ChatMessage>[
        _m('a', 'x', noon),
        _m('b', 'x', noon.add(const Duration(minutes: 1))),
        _m('c', 'x', noon.add(const Duration(minutes: 2))),
      ]);
      final List<MessageRow> msgs = rows.whereType<MessageRow>().toList();
      expect(msgs.map((MessageRow r) => r.firstInRun).toList(), <bool>[true, false, false]);
      expect(msgs.map((MessageRow r) => r.lastInRun).toList(), <bool>[false, false, true]);
    });

    test('another sender or a long pause starts a new run', () {
      final List<MessageRow> msgs = chatRows(<ChatMessage>[
        _m('a', 'x', noon),
        _m('b', 'y', noon.add(const Duration(minutes: 1))),
        _m('c', 'y', noon.add(const Duration(minutes: 30))),
      ]).whereType<MessageRow>().toList();
      expect(msgs.map((MessageRow r) => r.firstInRun).toList(), <bool>[true, true, true]);
      expect(msgs.map((MessageRow r) => r.lastInRun).toList(), <bool>[true, true, true]);
    });

    test('a new day adds a heading and breaks the run', () {
      final List<ChatRow> rows = chatRows(<ChatMessage>[
        _m('a', 'x', DateTime(2026, 11, 13, 23, 59)),
        _m('b', 'x', DateTime(2026, 11, 14, 0, 1)),
      ]);
      expect(rows.whereType<DayRow>().length, 2);
      final List<MessageRow> msgs = rows.whereType<MessageRow>().toList();
      expect(msgs[0].lastInRun, true);
      expect(msgs[1].firstInRun, true);
    });

    test('system lines never join a run', () {
      final List<MessageRow> msgs = chatRows(<ChatMessage>[
        _m('a', 'x', noon),
        _m('s', 'x', noon, kind: MessageKind.system),
        _m('b', 'x', noon),
      ]).whereType<MessageRow>().toList();
      expect(msgs.map((MessageRow r) => r.firstInRun).toList(), <bool>[true, true, true]);
    });
  });
}
