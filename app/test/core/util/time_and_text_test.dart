import 'package:ajdabiya_play/core/util/libya_time.dart';
import 'package:ajdabiya_play/core/util/text_utils.dart';
import 'package:ajdabiya_play/core/util/time_format.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group("Libya's clock", () {
    test('a moment from the server shows the time in Libya, wherever the phone is', () {
      expect(libyaTime(DateTime.parse('2026-12-25T19:00:00Z')), DateTime(2026, 12, 25, 21));
      expect(libyaTime(DateTime.parse('2026-12-25T21:00:00+02:00')), DateTime(2026, 12, 25, 21));
      expect(libyaTime(DateTime.parse('2026-12-25T23:30:00Z')), DateTime(2026, 12, 26, 1, 30));
    });

    test('and goes back as the same moment', () {
      expect(toServerTime(DateTime(2026, 12, 25, 21)), '2026-12-25T19:00:00.000Z');
      expect(toServerTime(DateTime(2026, 12, 26, 1, 30)), '2026-12-25T23:30:00.000Z');
      expect(toServerDay(DateTime(2027, 1, 5)), '2027-01-05');
    });
  });

  group('Times as people read them', () {
    test('the clock', () {
      expect(clock(DateTime(2026, 1, 1, 21, 5), arabic: true), '9:05 م');
      expect(clock(DateTime(2026, 1, 1), arabic: true), '12:00 ص');
      expect(clock(DateTime(2026, 1, 1, 12), arabic: false), '12:00 PM');
    });

    test('money', () {
      expect(money(120, arabic: true), '120 د.ل');
      expect(money(120, arabic: false), 'LYD 120');
    });
  });

  group('Initials', () {
    test('the article does not count', () {
      expect(initialsOf('المهدي'), 'م');
      expect(initialsOf('يوسف المبروك'), 'ي');
      expect(initialsOf('Ali Al-Obeidi'), 'AO');
      expect(initialsOf('Youssef Al-Mabrouk'), 'YM');
      expect(initialsOf('Al Pacino'), 'AP');
      expect(initialsOf('  '), '?');
    });
  });
}
