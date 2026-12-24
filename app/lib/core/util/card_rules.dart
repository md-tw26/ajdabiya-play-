// Bank-card checks as plain Dart. Only the digits ever leave the form: the
// payment layer sees a card number, the UI shows the last four.

/// The Luhn checksum every card number must pass.
bool luhnValid(String digits) {
  final String d = digits.replaceAll(RegExp(r'\s'), '');
  if (d.length < 12 || d.length > 19 || int.tryParse(d) == null) {
    return false;
  }
  int sum = 0;
  bool double = false;
  for (int i = d.length - 1; i >= 0; i--) {
    int n = d.codeUnitAt(i) - 48;
    if (double) {
      n *= 2;
      if (n > 9) {
        n -= 9;
      }
    }
    sum += n;
    double = !double;
  }
  return sum % 10 == 0;
}

/// "4242424242424242" → "4242 4242 4242 4242".
String formatCardNumber(String raw) {
  final String d = raw.replaceAll(RegExp(r'[^0-9]'), '');
  final StringBuffer out = StringBuffer();
  for (int i = 0; i < d.length && i < 19; i++) {
    if (i > 0 && i % 4 == 0) {
      out.write(' ');
    }
    out.write(d[i]);
  }
  return out.toString();
}

/// "MM/YY" that is a real month and not yet past.
bool expiryValid(String value, DateTime now) {
  final RegExpMatch? m = RegExp(r'^(\d{2})\s*/\s*(\d{2})$').firstMatch(value.trim());
  if (m == null) {
    return false;
  }
  final int month = int.parse(m.group(1)!);
  final int year = 2000 + int.parse(m.group(2)!);
  if (month < 1 || month > 12) {
    return false;
  }
  // A card is good through the last day of its month, so it is still valid
  // all of that month and expired from the first day of the next.
  return !DateTime(year, month).isBefore(DateTime(now.year, now.month));
}

/// Inserts the slash while typing: "1227" → "12/27".
String formatExpiry(String raw) {
  final String d = raw.replaceAll(RegExp(r'[^0-9]'), '');
  if (d.length <= 2) {
    return d;
  }
  return '${d.substring(0, 2)}/${d.substring(2, d.length > 4 ? 4 : d.length)}';
}

enum CardBrand { visa, mastercard, other }

CardBrand cardBrand(String raw) {
  final String d = raw.replaceAll(RegExp(r'[^0-9]'), '');
  if (d.startsWith('4')) {
    return CardBrand.visa;
  }
  final int two = d.length >= 2 ? int.parse(d.substring(0, 2)) : 0;
  if ((two >= 51 && two <= 55) ||
      (d.length >= 4 && int.parse(d.substring(0, 4)) >= 2221 && int.parse(d.substring(0, 4)) <= 2720)) {
    return CardBrand.mastercard;
  }
  return CardBrand.other;
}

/// Where the caret goes in [formatted] so it sits after the same number of
/// digits it followed before formatting. Spaces and slashes are skipped, so
/// typing in the middle of a card number does not throw the caret to the end.
int caretAfterDigits(String formatted, int digitsBefore) {
  int offset = 0;
  int seen = 0;
  while (offset < formatted.length && seen < digitsBefore) {
    final int c = formatted.codeUnitAt(offset);
    if (c >= 48 && c <= 57) {
      seen++;
    }
    offset++;
  }
  return offset;
}

/// How many digits are in [text] before [caret].
int digitsBeforeCaret(String text, int caret) {
  final int end = caret < 0 ? text.length : (caret > text.length ? text.length : caret);
  return RegExp(r'[0-9]').allMatches(text.substring(0, end)).length;
}
