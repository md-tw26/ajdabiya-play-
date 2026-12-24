// Plain-Dart date and time formatting for the two languages.
//
// Digits stay Western (0-9): that is what people in Libya read on prices,
// phone numbers and clocks.

const List<String> _monthsAr = <String>[
  'يناير',
  'فبراير',
  'مارس',
  'أبريل',
  'مايو',
  'يونيو',
  'يوليو',
  'أغسطس',
  'سبتمبر',
  'أكتوبر',
  'نوفمبر',
  'ديسمبر',
];

const List<String> _monthsEn = <String>[
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

// DateTime.weekday: Monday = 1 … Sunday = 7.
const List<String> _daysAr = <String>[
  'الاثنين',
  'الثلاثاء',
  'الأربعاء',
  'الخميس',
  'الجمعة',
  'السبت',
  'الأحد',
];

const List<String> _daysEn = <String>[
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

const List<String> _daysShortAr = <String>['اثنين', 'ثلاثاء', 'أربعاء', 'خميس', 'جمعة', 'سبت', 'أحد'];

const List<String> _daysShortEn = <String>['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

String monthName(int month, {required bool arabic}) => (arabic ? _monthsAr : _monthsEn)[month - 1];

String weekdayName(DateTime d, {required bool arabic, bool short = false}) {
  final int i = d.weekday - 1;
  if (short) {
    return (arabic ? _daysShortAr : _daysShortEn)[i];
  }
  return (arabic ? _daysAr : _daysEn)[i];
}

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

bool sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

/// "9:30 م" / "9:30 PM".
String clock(DateTime t, {required bool arabic}) {
  final int h12 = t.hour % 12 == 0 ? 12 : t.hour % 12;
  final String m = t.minute.toString().padLeft(2, '0');
  final bool pm = t.hour >= 12;
  final String suffix = arabic ? (pm ? 'م' : 'ص') : (pm ? 'PM' : 'AM');
  return '$h12:$m $suffix';
}

/// "12 أكتوبر" / "12 Oct", with the year when it is not this year.
String dayMonth(DateTime d, DateTime now, {required bool arabic}) {
  final String base = '${d.day} ${monthName(d.month, arabic: arabic)}';
  return d.year == now.year ? base : '$base ${d.year}';
}

/// "اليوم" / "غداً" / "الخميس 14 نوفمبر".
String dayLabel(DateTime d, DateTime now, {required bool arabic}) {
  final DateTime a = dateOnly(d);
  final DateTime b = dateOnly(now);
  final int diff = a.difference(b).inDays;
  if (diff == 0) {
    return arabic ? 'اليوم' : 'Today';
  }
  if (diff == 1) {
    return arabic ? 'غداً' : 'Tomorrow';
  }
  if (diff == -1) {
    return arabic ? 'أمس' : 'Yesterday';
  }
  return '${weekdayName(d, arabic: arabic)} ${dayMonth(d, now, arabic: arabic)}';
}

/// "الآن" / "5 د" / "3 س" / "أمس" / "12 أكتوبر": the age of a post or message.
String ago(DateTime then, DateTime now, {required bool arabic}) {
  final Duration d = now.difference(then);
  if (d.inSeconds < 45) {
    return arabic ? 'الآن' : 'now';
  }
  if (d.inMinutes < 60) {
    return arabic ? '${d.inMinutes} د' : '${d.inMinutes}m';
  }
  if (d.inHours < 24) {
    return arabic ? '${d.inHours} س' : '${d.inHours}h';
  }
  if (d.inDays == 1) {
    return arabic ? 'أمس' : 'Yesterday';
  }
  if (d.inDays < 7) {
    return arabic ? '${d.inDays} أيام' : '${d.inDays}d';
  }
  return dayMonth(then, now, arabic: arabic);
}

/// "1 س 30 د" / "1h 30m".
String durationLabel(int minutes, {required bool arabic}) {
  final int h = minutes ~/ 60;
  final int m = minutes % 60;
  if (h == 0) {
    return arabic ? '$m د' : '${m}m';
  }
  if (m == 0) {
    return arabic ? '$h س' : '${h}h';
  }
  return arabic ? '$h س $m د' : '${h}h ${m}m';
}

/// "90 د.ل" / "LYD 90".
String money(int dinars, {required bool arabic}) => arabic ? '$dinars د.ل' : 'LYD $dinars';
