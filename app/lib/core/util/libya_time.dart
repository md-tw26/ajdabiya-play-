// One clock for the whole app.
//
// A pitch opens at four in the afternoon in Ajdabiya, also for someone whose
// phone is set to another country. So every moment that comes from the server
// is turned into Libya's wall clock, and "now" is read from the same clock.
// On a phone in Libya this changes nothing.

/// How far Libya is from UTC. The server confirms it when the app starts, so a
/// change of the country's clock needs no new version of the app.
Duration libyaOffset = const Duration(hours: 2);

/// [moment] as a clock on a wall in Libya shows it.
DateTime libyaTime(DateTime moment) {
  final DateTime d = moment.toUtc().add(libyaOffset);
  return DateTime(d.year, d.month, d.day, d.hour, d.minute, d.second, d.millisecond);
}

/// What time it is in Libya.
DateTime clockNow() => libyaTime(DateTime.now());

/// A moment on Libya's clock, the way the server reads it.
String toServerTime(DateTime wall) {
  final DateTime utc = DateTime.utc(
    wall.year,
    wall.month,
    wall.day,
    wall.hour,
    wall.minute,
    wall.second,
  ).subtract(libyaOffset);
  return utc.toIso8601String();
}

/// "2026-11-05": a day, without a time.
String toServerDay(DateTime day) =>
    '${day.year.toString().padLeft(4, '0')}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';
