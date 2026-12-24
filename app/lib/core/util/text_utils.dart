// Plain-Dart text helpers: no Flutter imports, so they are easy to test.

/// A hash that is the same on every platform and every run (String.hashCode
/// is not promised to be). Used to give a name a stable avatar color.
///
/// Kept under 2^31 at every step, so it is also exact in JavaScript numbers.
int stableHash(String text) {
  int h = 7;
  for (final int unit in text.codeUnits) {
    h = (h * 31 + unit) & 0x7FFFFFFF;
  }
  return h;
}

final RegExp _tashkeel = RegExp('[ً-ٰٟـ]');
final RegExp _spaces = RegExp(r'\s+');

/// Folds Arabic spelling variants so a search for "احمد" finds "أحمد" and
/// "فاطمه" finds "فاطمة": removes diacritics and tatweel, unifies the alef,
/// yaa, taa marbuta and hamza forms, turns Arabic-Indic digits into ASCII
/// digits, lowercases Latin letters and collapses whitespace.
String normalizeText(String input) {
  final StringBuffer out = StringBuffer();
  final String stripped = input.replaceAll(_tashkeel, '');
  for (final int c in stripped.runes) {
    switch (c) {
      case 0x0623: // أ
      case 0x0625: // إ
      case 0x0622: // آ
      case 0x0671: // ٱ
        out.writeCharCode(0x0627); // ا
      case 0x0649: // ى
      case 0x0626: // ئ
        out.writeCharCode(0x064A); // ي
      case 0x0629: // ة
        out.writeCharCode(0x0647); // ه
      case 0x0624: // ؤ
        out.writeCharCode(0x0648); // و
      default:
        if (c >= 0x0660 && c <= 0x0669) {
          out.writeCharCode(0x30 + (c - 0x0660));
        } else if (c >= 0x06F0 && c <= 0x06F9) {
          out.writeCharCode(0x30 + (c - 0x06F0));
        } else {
          out.writeCharCode(c);
        }
    }
  }
  return out.toString().toLowerCase().replaceAll(_spaces, ' ').trim();
}

/// Arabic-Indic (٠-٩) and Persian (۰-۹) digits as 0-9; the text is otherwise
/// unchanged, and every character maps to exactly one character.
String toWesternDigits(String input) {
  final StringBuffer out = StringBuffer();
  for (final int c in input.runes) {
    if (c >= 0x0660 && c <= 0x0669) {
      out.writeCharCode(0x30 + (c - 0x0660));
    } else if (c >= 0x06F0 && c <= 0x06F9) {
      out.writeCharCode(0x30 + (c - 0x06F0));
    } else {
      out.writeCharCode(c);
    }
  }
  return out.toString();
}

bool isArabicText(String text) {
  for (final int c in text.runes) {
    if (c >= 0x0600 && c <= 0x06FF) {
      return true;
    }
  }
  return false;
}

/// The letters inside an avatar. Arabic names give one letter (two adjacent
/// Arabic letters would join into a word); Latin names give two.
String initialsOf(String name) {
  final List<String> words = name.trim().split(_spaces).where((String w) => w.isNotEmpty).toList();
  if (words.isEmpty) {
    return '?';
  }
  String first(String word) {
    // Skip the article: "المهدي" starts with "م", "Al-Mahdi" with "M".
    String w = word.replaceFirst(RegExp(r'^(al|el)-(?=.)', caseSensitive: false), '');
    if (w.startsWith('ال') && w.length > 3) {
      w = w.substring(2);
    }
    return String.fromCharCode(w.runes.first);
  }

  if (isArabicText(name)) {
    return first(words.first);
  }
  if (words.length == 1) {
    return first(words.first).toUpperCase();
  }
  return (first(words[0]) + first(words[1])).toUpperCase();
}

/// "12", "1.2K", "3.4M" — compact counts for followers and likes.
String compactCount(int n) {
  if (n < 1000) {
    return '$n';
  }
  if (n < 1000000) {
    final double k = n / 1000;
    return '${k >= 10 ? k.round() : _trim(k)}K';
  }
  final double m = n / 1000000;
  return '${m >= 10 ? m.round() : _trim(m)}M';
}

String _trim(double v) {
  final String s = v.toStringAsFixed(1);
  return s.endsWith('.0') ? s.substring(0, s.length - 2) : s;
}
