import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui_tokens.dart';
import 'package:ajdabiya_play/core/util/bi.dart';
import 'package:ajdabiya_play/core/util/libya_time.dart';
import 'package:ajdabiya_play/core/util/time_format.dart' as tf;
import 'package:ajdabiya_play/core/util/validators.dart';

/// Picks the Arabic or the English string for the current locale. Every text
/// stands in both languages next to the widget that shows it, so a changed
/// sentence is changed in one place.
String tr(BuildContext context, String ar, String en) =>
    Localizations.localeOf(context).languageCode == 'ar' ? ar : en;

/// Keeps a left-to-right run (a phone number, a username, a code) in order
/// inside Arabic text. Money and clocks carry Arabic letters: they go through
/// [L10n.fmtMoney] and [L10n.fmtClock], never through this.
String ltr(String text) => '\u2066$text\u2069';

extension L10n on BuildContext {
  /// `context.t('مرحباً', 'Hello')`.
  String t(String ar, String en) => isArabic ? ar : en;

  /// A [Bi] from the data layer in the current language.
  String bi(Bi value) => isArabic ? value.ar : value.en;

  /// A score between two teams, "5 – 4". The first team's number stands on the
  /// first team's side: on the right in Arabic, on the left in English.
  String score(int a, int b) => isArabic ? '\u2067$a – $b\u2069' : ltr('$a – $b');

  String fmtAgo(DateTime then) => tf.ago(then, clockNow(), arabic: isArabic);

  String fmtDay(DateTime d) => tf.dayLabel(d, clockNow(), arabic: isArabic);

  String fmtDayMonth(DateTime d) => tf.dayMonth(d, clockNow(), arabic: isArabic);

  /// Keeps a value of several parts ("180 د.ل", "9:00 م") in one piece and in
  /// the app's own direction, whatever text stands around it.
  String whole(String text) => isArabic ? '\u2067$text\u2069' : ltr(text);

  String fmtClock(DateTime d) => whole(tf.clock(d, arabic: isArabic));

  /// "180 د.ل" or "LYD 180". A [sign] stays on the left of the number in both
  /// languages.
  String fmtMoney(int dinars, {String sign = ''}) {
    final String text = tf.money(dinars, arabic: isArabic);
    return whole(sign.isEmpty ? text : text.replaceFirst('$dinars', ltr('$sign$dinars')));
  }

  String fmtDuration(int minutes) => tf.durationLabel(minutes, arabic: isArabic);

  String fmtWeekday(DateTime d, {bool short = false}) => tf.weekdayName(d, arabic: isArabic, short: short);

  /// "الخميس 21:00" style: day label plus clock.
  String fmtWhen(DateTime d) => '${fmtDay(d)} · ${fmtClock(d)}';

  /// A number with its noun, in the right plural for the language:
  /// `context.countOf(3, ar: ('منشور', 'منشوران', 'منشورات', 'منشوراً'),
  /// en: ('post', 'posts'))` gives "3 منشورات" or "3 posts".
  String countOf(
    int n, {
    required (String one, String two, String few, String many) ar,
    required (String one, String many) en,
  }) {
    if (!isArabic) {
      return n == 1 ? '1 ${en.$1}' : '$n ${en.$2}';
    }
    if (n == 1) {
      return ar.$1;
    }
    if (n == 2) {
      return ar.$2;
    }
    // 0 and 3–10 take the plural; 11 and over take the singular accusative.
    return (n >= 11) ? '$n ${ar.$4}' : '$n ${ar.$3}';
  }

  String fieldMessage(FieldError e) => switch (e) {
    FieldError.required => t('هذا الحقل مطلوب', 'This field is required'),
    FieldError.invalidEmail => t('أدخل بريداً إلكترونياً صحيحاً', 'Enter a valid email address'),
    FieldError.invalidPhone => t(
      'أدخل رقماً ليبياً صحيحاً مثل 0912345678',
      'Enter a valid Libyan number, e.g. 0912345678',
    ),
    FieldError.shortPassword => t('كلمة المرور 8 أحرف على الأقل', 'Use at least 8 characters'),
    FieldError.weakPassword => t('أضف حروفاً وأرقاماً معاً', 'Mix letters and numbers'),
    FieldError.passwordMismatch => t('كلمتا المرور غير متطابقتين', 'Passwords do not match'),
    FieldError.invalidUsername => t(
      'من 3 إلى 20 حرفاً لاتينياً أو رقماً أو _ ويبدأ بحرف',
      '3–20 letters, numbers, _ or . and start with a letter',
    ),
    FieldError.tooShort => t('قصير جداً', 'Too short'),
    FieldError.invalidCode => t('الرمز مكوّن من 6 أرقام', 'The code has 6 digits'),
  };
}
