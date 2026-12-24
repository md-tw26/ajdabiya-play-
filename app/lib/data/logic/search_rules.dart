import 'dart:math' as math;

import 'package:ajdabiya_play/core/util/text_utils.dart';

/// The words of a search, folded the same way as the text it is matched to
/// (so "احمد" finds "أحمد", and "٣" finds "3").
List<String> queryTokens(String query) =>
    normalizeText(query).split(' ').where((String s) => s.isNotEmpty).toList();

/// How well [fields] match every token. 0 means at least one token is missing
/// from all of them; otherwise higher is better. The first field is the
/// title and counts triple.
int matchScore(List<String> tokens, List<String> fields) {
  if (tokens.isEmpty) {
    return 0;
  }
  final List<String> hay = fields.map(normalizeText).toList();
  int total = 0;
  for (final String token in tokens) {
    int best = 0;
    for (int i = 0; i < hay.length; i++) {
      final String field = hay[i];
      int s = 0;
      if (field == token) {
        s = 6;
      } else if (field.startsWith(token)) {
        s = 5;
      } else if (field.split(' ').any((String w) => w.startsWith(token))) {
        s = 4;
      } else if (field.contains(token)) {
        s = 2;
      }
      best = math.max(best, i == 0 ? s * 3 : s);
    }
    if (best == 0) {
      return 0;
    }
    total += best;
  }
  return total;
}
