import 'package:ajdabiya_play/core/util/validators.dart';
import 'package:ajdabiya_play/data/logic/booking_rules.dart';
import 'package:ajdabiya_play/data/logic/support_rules.dart';
import 'package:ajdabiya_play/features/support/faq_content.dart';
import 'package:flutter_test/flutter_test.dart';

void check(bool ok, String what) => expect(ok, isTrue, reason: what);

void main() {
  group('Support rules', () {
    test('Ticket validation', () {
      check(validateTicketSubject(null) == FieldError.required, 'subject: null is required');
      check(validateTicketSubject('   ') == FieldError.required, 'subject: blanks are required');
      check(validateTicketSubject('abc') == FieldError.tooShort, 'subject: 3 letters is short');
      check(validateTicketSubject('  abc  ') == FieldError.tooShort, 'subject: trimmed before measuring');
      check(validateTicketSubject('مشكلة') == null, 'subject: ok');
      check(validateTicketMessage('قصير') == FieldError.tooShort, 'message: short');
      check(validateTicketMessage('') == FieldError.required, 'message: empty');
      check(validateTicketMessage('هذه رسالة كافية الطول') == null, 'message: ok');
      check(validateTicketMessage('1234567890') == null, 'message: exactly the minimum');
      check(validateTicketMessage('123456789') == FieldError.tooShort, 'message: one under');
    });

    test('Categories', () {
      for (final String k in kTicketCategories) {
        final String ar = ticketCategoryLabel(k).ar;
        check(ar != 'أخرى' || k == 'other', 'category $k has its own label');
      }
      for (final String k in <String>['spam', 'abuse', 'fake', 'inappropriate']) {
        check(ticketCategoryLabel(k).en != 'Other', 'report reason $k has a label');
      }
      check(ticketCategoryLabel('nonsense').en == 'Other', 'unknown category falls back to Other');
    });

    test('The copy must agree with the booking rules (change one, change both)', () {
      check(
        kFullRefundWindow.inHours == 6,
        'FAQ says 6 hours; kFullRefundWindow is ${kFullRefundWindow.inHours}',
      );
      final String refundAr = kFaq
          .expand((FaqTopic t) => t.items)
          .firstWhere((FaqItem i) => i.id == 'cancel')
          .a
          .ar;
      check(refundAr.contains('6 ساعات'), 'refund answer mentions 6 hours');
      final String holdEn = kFaq
          .expand((FaqTopic t) => t.items)
          .firstWhere((FaqItem i) => i.id == 'hold')
          .a
          .en;
      check(holdEn.contains('5 minutes'), 'hold answer mentions 5 minutes');
    });

    test('The FAQ itself', () {
      final List<FaqItem> all = kFaq.expand((FaqTopic t) => t.items).toList();
      check(all.length >= 12, 'at least a dozen questions (${all.length})');
      check(all.map((FaqItem i) => i.id).toSet().length == all.length, 'every question id is unique');
      check(kFaq.map((FaqTopic t) => t.id).toSet().length == kFaq.length, 'every topic id is unique');
      for (final FaqItem i in all) {
        check(i.q.ar.trim().isNotEmpty && i.q.en.trim().isNotEmpty, '${i.id}: question in both languages');
        check(i.a.ar.trim().length > 20 && i.a.en.trim().length > 20, '${i.id}: answer in both languages');
        check(!i.a.ar.contains('\$') && !i.a.en.contains('\$'), '${i.id}: no un-interpolated placeholder');
      }
      for (final FaqTopic t in kFaq) {
        check(t.items.isNotEmpty, 'topic ${t.id} has questions');
      }
    });

    test('Search', () {
      check(searchFaq(kFaq, '', arabic: true).isEmpty, 'empty query finds nothing');
      check(searchFaq(kFaq, '   ', arabic: true).isEmpty, 'blank query finds nothing');
      check(searchFaq(kFaq, 'zzzzqqq', arabic: false).isEmpty, 'nonsense finds nothing');

      final List<FaqItem> pw = searchFaq(kFaq, 'كلمة المرور', arabic: true);
      check(
        pw.isNotEmpty && (pw.first.id == 'password' || pw.first.id == 'forgot'),
        'Arabic: "كلمة المرور" finds the password questions first (${pw.map((FaqItem i) => i.id).take(3)})',
      );
      check(
        pw.any((FaqItem i) => i.id == 'password') && pw.any((FaqItem i) => i.id == 'forgot'),
        'both password answers found',
      );

      final List<FaqItem> refund = searchFaq(kFaq, 'refund', arabic: false);
      check(
        refund.isNotEmpty && refund.first.id == 'cancel',
        'English: refund finds the cancel answer first (${refund.map((FaqItem i) => i.id).take(3)})',
      );

      final List<FaqItem> crossLang = searchFaq(kFaq, 'refund', arabic: true);
      check(
        crossLang.any((FaqItem i) => i.id == 'cancel'),
        'an English word still finds the answer while the app is in Arabic',
      );

      // Arabic letter variants fold together: "الغاء" finds "الإلغاء".
      final List<FaqItem> fold = searchFaq(kFaq, 'الغاء الحجز', arabic: true);
      check(
        fold.any((FaqItem i) => i.id == 'cancel'),
        'alef variants fold: الغاء finds الإلغاء (${fold.map((FaqItem i) => i.id).take(3)})',
      );

      // Every word must be present.
      final List<FaqItem> both = searchFaq(kFaq, 'wallet card', arabic: false);
      check(
        both.every(
          (FaqItem i) => i.q.en.toLowerCase().contains('wallet') || i.a.en.toLowerCase().contains('wallet'),
        ),
        'all words must match',
      );

      // Results do not repeat a question.
      final List<FaqItem> any = searchFaq(kFaq, 'the', arabic: false);
      check(any.map((FaqItem i) => i.id).toSet().length == any.length, 'no duplicates in results');

      // Stable: the same search twice gives the same order.
      final String a1 = searchFaq(kFaq, 'booking', arabic: false).map((FaqItem i) => i.id).join(',');
      final String a2 = searchFaq(kFaq, 'booking', arabic: false).map((FaqItem i) => i.id).join(',');
      check(a1 == a2 && a1.isNotEmpty, 'search order is stable');
    });
  });
}
