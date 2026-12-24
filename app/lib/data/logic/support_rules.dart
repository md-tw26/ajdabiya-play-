import 'package:ajdabiya_play/core/util/bi.dart';
import 'package:ajdabiya_play/core/util/validators.dart';
import 'package:ajdabiya_play/data/logic/search_rules.dart';

/// Why someone writes to the team. The key is what a ticket stores.
const List<String> kTicketCategories = <String>['account', 'booking', 'payment', 'match', 'other'];

const int kSubjectMin = 4;
const int kSubjectMax = 80;
const int kMessageMin = 10;
const int kMessageMax = 800;

FieldError? validateTicketSubject(String? value) {
  final String v = (value ?? '').trim();
  if (v.isEmpty) {
    return FieldError.required;
  }
  return v.length < kSubjectMin ? FieldError.tooShort : null;
}

FieldError? validateTicketMessage(String? value) {
  final String v = (value ?? '').trim();
  if (v.isEmpty) {
    return FieldError.required;
  }
  return v.length < kMessageMin ? FieldError.tooShort : null;
}

/// What a ticket's category is called. Covers the reasons used by reports
/// too, and falls back to "other" for a key it does not know.
Bi ticketCategoryLabel(String key) => switch (key) {
  'account' => const Bi('الحساب', 'Account'),
  'booking' => const Bi('الحجز', 'Booking'),
  'payment' => const Bi('الدفع والمحفظة', 'Payment and wallet'),
  'match' => const Bi('المباريات والفرق', 'Matches and teams'),
  'spam' => const Bi('رسائل مزعجة', 'Spam'),
  'abuse' => const Bi('إساءة', 'Abuse'),
  'fake' => const Bi('محتوى مضلل', 'Misleading'),
  'inappropriate' => const Bi('محتوى غير لائق', 'Inappropriate'),
  _ => const Bi('أخرى', 'Other'),
};

// -------------------------------------------------------------------- FAQ ---

class FaqItem {
  const FaqItem({required this.id, required this.q, required this.a});

  final String id;
  final Bi q;
  final Bi a;
}

class FaqTopic {
  const FaqTopic({required this.id, required this.title, required this.items});

  final String id;
  final Bi title;
  final List<FaqItem> items;
}

/// The questions that match [query], best first. An empty query finds
/// nothing. A word in the question counts for more than one in the answer,
/// and either language matches, so an English word still finds an answer
/// while the app is in Arabic.
List<FaqItem> searchFaq(Iterable<FaqTopic> topics, String query, {required bool arabic}) {
  final List<String> tokens = queryTokens(query);
  if (tokens.isEmpty) {
    return const <FaqItem>[];
  }
  final List<(FaqItem, int, int)> scored = <(FaqItem, int, int)>[];
  int order = 0;
  for (final FaqTopic topic in topics) {
    for (final FaqItem item in topic.items) {
      final int score = matchScore(
        tokens,
        arabic
            ? <String>[item.q.ar, item.a.ar, item.q.en, item.a.en]
            : <String>[item.q.en, item.a.en, item.q.ar, item.a.ar],
      );
      if (score > 0) {
        scored.add((item, score, order));
      }
      order++;
    }
  }
  // Best score first; the order they are written in breaks ties.
  scored.sort(((FaqItem, int, int) a, (FaqItem, int, int) b) {
    final int byScore = b.$2.compareTo(a.$2);
    return byScore != 0 ? byScore : a.$3.compareTo(b.$3);
  });
  return <FaqItem>[for (final (FaqItem, int, int) s in scored) s.$1];
}
