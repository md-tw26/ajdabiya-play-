import 'package:ajdabiya_play/core/util/bi.dart';
import 'package:ajdabiya_play/data/logic/notification_rules.dart';
import 'package:ajdabiya_play/data/models/misc_models.dart';
import 'package:flutter_test/flutter_test.dart';

void check(String name, bool ok) => expect(ok, isTrue, reason: name);

AppNotification n(String id, NotifKind kind, DateTime at, {bool read = false}) =>
    AppNotification(id: id, kind: kind, at: at, text: const Bi('x', 'x'), read: read);

void main() {
  group('Notification rules', () {
    test('Every rule holds', () {
      final DateTime now = DateTime(2026, 11, 18, 12);
      final List<AppNotification> list = <AppNotification>[
        n('a', NotifKind.like, now),
        n('b', NotifKind.challenge, now.subtract(const Duration(hours: 3))),
        n('c', NotifKind.system, now.subtract(const Duration(days: 1)), read: true),
        n('d', NotifKind.booking, now.subtract(const Duration(days: 1, hours: 2)), read: true),
        n('e', NotifKind.follow, now.subtract(const Duration(days: 5)), read: true),
      ];
      check('all', countFor(list, NotifFilter.all) == 5);
      check('unread', countFor(list, NotifFilter.unread) == 2);
      check('social', countFor(list, NotifFilter.social) == 2);
      check('play', countFor(list, NotifFilter.play) == 2);
      final List<NotifDay> days = groupByDay(list);
      check('3 days', days.length == 3);
      check('day sizes', days[0].items.length == 2 && days[1].items.length == 2 && days[2].items.length == 1);
      check('day order', days[0].day.isAfter(days[1].day) && days[1].day.isAfter(days[2].day));
      check('day is midnight', days[0].day == DateTime(2026, 11, 18));
      check('empty', groupByDay(const <AppNotification>[]).isEmpty);
      final AppNotification sys = n('s', NotifKind.system, now);
      check('system in all', matchesFilter(sys, NotifFilter.all));
      check('system not social', !matchesFilter(sys, NotifFilter.social));
      check('system not play', !matchesFilter(sys, NotifFilter.play));
    });
  });
}
