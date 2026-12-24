import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/net/api_failure.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/core/util/bi.dart';
import 'package:ajdabiya_play/state/outcome.dart';

/// Why something did not work, in words, for every code the server can answer
/// with. A code this version does not know falls back to a general sentence.
String failureText(BuildContext context, ApiFailure f) {
  final Bi text = _texts[f.code] ?? _general;
  final int? wait = f.retryAfter;
  if (wait != null && wait > 5 && _timed.contains(f.code)) {
    return '${context.bi(text)} ${context.t('حاول بعد ${_wait(wait, arabic: true)}.', 'Try again in ${_wait(wait, arabic: false)}.')}';
  }
  return context.bi(text);
}

/// Shows a toast when [r] failed, and says whether it did:
/// `if (showFailure(context, r)) return;`
bool showFailure(BuildContext context, Outcome<Object?> r) {
  final ApiFailure? f = r.failure;
  if (f == null) {
    return false;
  }
  if (context.mounted) {
    toastFailure(context, f);
  }
  return true;
}

void toastFailure(BuildContext context, ApiFailure f) {
  if (f.code == 'session_ended') {
    return; // The sign-in screen explains it.
  }
  UiToast.error(failureText(context, f));
}

String _wait(int seconds, {required bool arabic}) {
  if (seconds < 60) {
    return arabic ? '$seconds ثانية' : '$seconds seconds';
  }
  final int minutes = (seconds / 60).ceil();
  if (minutes < 60) {
    return arabic ? '$minutes دقيقة' : '$minutes min';
  }
  final int hours = (minutes / 60).ceil();
  return arabic ? (hours == 1 ? 'ساعة' : '$hours ساعات') : '$hours h';
}

const Set<String> _timed = <String>{
  'account_locked',
  'resend_too_soon',
  'too_many_codes',
  'too_many_requests',
};

const Bi _general = Bi('تعذّر تنفيذ الطلب. حاول مجدداً.', 'That did not work. Please try again.');

const Map<String, Bi> _texts = <String, Bi>{
  // ---- the connection
  'offline': Bi(
    'لا يوجد اتصال بالخادم. تحقق من الإنترنت.',
    'Could not reach the server. Check your internet.',
  ),
  'timeout': Bi('الاتصال بطيء جداً. حاول مجدداً.', 'The connection is too slow. Try again.'),
  'server_error': Bi('حدث خطأ في الخادم. نعمل على إصلاحه.', 'Something went wrong on our side.'),
  'too_many_requests': Bi('محاولات كثيرة متتالية.', 'Too many tries in a row.'),
  'conflict': Bi('سبقك شخص آخر. حدّث الصفحة وحاول.', 'Someone got there first. Refresh and try again.'),
  'not_found': Bi('لم يعد هذا موجوداً.', 'This no longer exists.'),
  'forbidden': Bi('ليست لديك صلاحية لهذا.', 'You are not allowed to do this.'),
  'invalid': Bi('تحقق من البيانات المُدخلة.', 'Check the details you entered.'),
  'sign_in_required': Bi('سجّل الدخول أولاً.', 'Sign in first.'),
  'session_ended': Bi('انتهت جلستك. سجّل الدخول من جديد.', 'Your session ended. Sign in again.'),
  // ---- accounts
  'invalid_credentials': Bi(
    'البريد أو رقم الهاتف أو كلمة المرور غير صحيحة',
    'The email, phone or password is not right',
  ),
  'account_locked': Bi('توقف الدخول مؤقتاً بسبب محاولات كثيرة.', 'Sign-in is paused after too many tries.'),
  'account_suspended': Bi('هذا الحساب موقوف. تواصل مع الدعم.', 'This account is suspended. Contact support.'),
  'email_taken': Bi('هذا البريد مسجّل من قبل', 'This email is already registered'),
  'phone_taken': Bi('هذا الرقم مسجّل من قبل', 'This number is already registered'),
  'username_taken': Bi('اسم المستخدم محجوز', 'That username is taken'),
  'invalid_phone': Bi(
    'أدخل رقماً ليبياً صحيحاً مثل 0912345678',
    'Enter a valid Libyan number, e.g. 0912345678',
  ),
  'invalid_role': Bi('لا يمكن اختيار هذا النوع من الحسابات', 'This account type cannot be chosen'),
  'short_password': Bi('كلمة المرور 8 أحرف على الأقل', 'Use at least 8 characters'),
  'weak_password': Bi('استعمل حروفاً وأرقاماً معاً', 'Mix letters and numbers'),
  'password_too_common': Bi(
    'كلمة المرور هذه شائعة ويسهل تخمينها. اختر غيرها.',
    'This password is common and easy to guess. Pick another.',
  ),
  'wrong_password': Bi('كلمة المرور غير صحيحة', 'The password is not right'),
  'same_password': Bi('اختر كلمة مرور مختلفة عن الحالية', 'Choose a password different from the current one'),
  'wrong_code': Bi('الرمز غير صحيح', 'That code is not right'),
  'code_expired': Bi('انتهت صلاحية الرمز. اطلب رمزاً جديداً.', 'The code has expired. Ask for a new one.'),
  'too_many_attempts': Bi('محاولات كثيرة. ابدأ من جديد.', 'Too many tries. Start again.'),
  'too_many_codes': Bi('طُلبت رموز كثيرة لهذا الرقم.', 'Too many codes were asked for this number.'),
  'resend_too_soon': Bi('أرسلنا رمزاً قبل قليل.', 'We have just sent a code.'),
  'wallet_not_empty': Bi(
    'في محفظتك رصيد. استعمله قبل حذف الحساب.',
    'There is money in your wallet. Use it before you delete the account.',
  ),
  'bookings_ahead': Bi('ألغِ حجوزاتك القادمة أولاً.', 'Cancel your coming bookings first.'),
  'owns_venues': Bi('أوقف ملاعبك مؤقتاً أولاً.', 'Pause your pitches first.'),
  // ---- posts and people
  'blocked': Bi('لا يمكنك التواصل مع هذا الشخص.', 'You cannot interact with this person.'),
  'person_gone': Bi('هذا الحساب لم يعد موجوداً.', 'This account no longer exists.'),
  'messages_closed': Bi('هذا الشخص لا يستقبل رسائل جديدة.', 'This person does not take new messages.'),
  'empty_post': Bi('اكتب شيئاً أولاً.', 'Write something first.'),
  'empty_comment': Bi('اكتب شيئاً أولاً.', 'Write something first.'),
  'empty_message': Bi('اكتب شيئاً أولاً.', 'Write something first.'),
  'bad_poll': Bi('اكتب سؤالاً وخيارين على الأقل.', 'Write a question and at least two answers.'),
  'bad_recruit': Bi('اختر ملعباً وموعداً لم يمضِ.', 'Choose a pitch and a time that has not passed.'),
  'bad_result': Bi('أدخل النتيجة.', 'Enter the score.'),
  'poll_closed': Bi('انتهى هذا الاستطلاع.', 'This poll is over.'),
  'already_voted': Bi('سبق أن صوّتّ في هذا الاستطلاع.', 'You have voted in this poll.'),
  'too_many_stories': Bi('وصلت إلى حد القصص لهذا اليوم.', 'That is enough stories for one day.'),
  'file_too_big': Bi('الملف كبير جداً.', 'The file is too big.'),
  'file_type': Bi('هذا النوع من الملفات غير مدعوم.', 'This kind of file is not supported.'),
  'upload_missing': Bi('لم يصل الملف. أرسله من جديد.', 'The file did not arrive. Send it again.'),
  // ---- booking and money
  'slot_taken': Bi('سبقك شخص آخر إلى هذا الوقت.', 'Someone else has just taken this time.'),
  'hold_expired': Bi('انتهت مهلة الحجز. اختر الوقت من جديد.', 'The hold ran out. Choose the time again.'),
  'venue_closed': Bi('هذا الملعب لا يستقبل الحجوزات الآن.', 'This pitch is not taking bookings now.'),
  'bad_time': Bi('لا يمكن الحجز في هذا الوقت.', 'This time cannot be booked.'),
  'in_past': Bi('هذا الوقت مضى. اختر وقتاً قادماً.', 'This time has passed. Choose a later one.'),
  'too_far': Bi('الحجز مفتوح لأسبوعين قادمين فقط.', 'Bookings open two weeks ahead.'),
  'finish_payment': Bi(
    'لديك دفع بالبطاقة لم يكتمل. أكمله أو انتظر قليلاً.',
    'Finish the card payment you started, or wait a little.',
  ),
  'too_many_cash': Bi(
    'لديك حجزان نقديان لم يُدفعا. ادفع لهذا الآن من المحفظة أو بالبطاقة.',
    'Two cash bookings are waiting. Pay for this one now.',
  ),
  'not_cancellable': Bi('لم يعد إلغاء هذا الحجز ممكناً.', 'This booking can no longer be cancelled.'),
  'not_possible': Bi('لا يمكن تنفيذ هذا على الحجز.', 'This cannot be done with this booking.'),
  'cannot_review': Bi(
    'يمكنك تقييم الملعب مرة واحدة بعد اللعب فيه.',
    'You can review a pitch once, after playing there.',
  ),
  'insufficient_funds': Bi('رصيد محفظتك لا يكفي.', 'Your wallet does not hold enough.'),
  'cards_off': Bi('الدفع بالبطاقة غير متاح بعد.', 'Card payments are not open yet.'),
  'bad_amount': Bi('هذا المبلغ خارج الحدود المسموحة.', 'This amount is outside the limits.'),
  'card_declined': Bi(
    'رفض البنك هذه البطاقة. جرّب بطاقة أخرى.',
    'The bank declined this card. Try another card.',
  ),
  'card_insufficient_funds': Bi(
    'رصيد البطاقة لا يكفي لهذه العملية.',
    'There is not enough money on this card.',
  ),
  'card_wrong_amount': Bi(
    'لم يُعتمد الدفع لأن المبلغ مختلف.',
    'The payment was refused: the amount did not match.',
  ),
  'card_timed_out': Bi('انتهى وقت الدفع. لم يُخصم شيء.', 'The payment ran out of time. Nothing was charged.'),
  'page_not_opened': Bi('تعذّر فتح صفحة الدفع.', 'The payment page could not be opened.'),
  'payment_waiting': Bi(
    'لم يصلنا تأكيد الدفع بعد. إذا دفعت فسيظهر المبلغ في محفظتك أو حجزك.',
    'We have not heard from the bank yet. If you paid, it will show in your wallet or booking.',
  ),
  'paid_too_late': Bi(
    'وصل الدفع بعد أن أخذ شخص آخر هذا الوقت. أضفنا المبلغ إلى محفظتك.',
    'The payment came after someone else took this time. The money is in your wallet.',
  ),
  // ---- running a pitch
  'bad_hours': Bi(
    'ساعة الإغلاق يجب أن تكون بعد الافتتاح.',
    'The closing hour must be after the opening hour.',
  ),
  // ---- teams, matches, tournaments
  'in_a_team': Bi('اللاعب عضو في فريق آخر.', 'The player is already in a team.'),
  'team_full': Bi('قائمة الفريق مكتملة.', 'The squad is full.'),
  'full': Bi('اكتملت الأماكن.', 'All places are taken.'),
  'clash': Bi('لديك مباراة أخرى في الوقت نفسه.', 'You have another match at this time.'),
  'closed': Bi('انتهى وقت هذا.', 'This is closed.'),
  'past': Bi('مضى هذا الموعد. اقترح موعداً آخر.', 'This time has passed. Suggest another.'),
  'creator': Bi(
    'أنت صاحب المباراة: ألغِها بدلاً من المغادرة.',
    'You created this match: cancel it instead of leaving.',
  ),
  'bad_size': Bi('عدد اللاعبين لا يناسب هذا الملعب.', 'This number of players does not fit the pitch.'),
  'not_played': Bi('متاح بعد انتهاء المباراة.', 'This opens after the match.'),
  'already_confirmed': Bi('هذه النتيجة نهائية.', 'This result is final.'),
  'already_entered': Bi(
    'سجّل الطرف الآخر نتيجة. أكّدها أو اعترض عليها.',
    'The other side entered a result. Confirm it or object.',
  ),
  'too_many_goals': Bi('أهداف اللاعبين أكثر من أهداف الفريق.', 'The scorers have more goals than the team.'),
  'not_a_player': Bi('هذا اللاعب لم يشارك في المباراة.', 'This player was not in the match.'),
  'already_sent': Bi(
    'تحدّيك السابق لهذا الفريق ينتظر الرد.',
    'Your last challenge to this team is waiting for an answer.',
  ),
  'answered': Bi('تم الرد على هذا التحدّي.', 'This challenge was answered.'),
  'already': Bi('فريقك مسجّل بالفعل.', 'Your team is already in.'),
  'too_few_teams': Bi('تحتاج البطولة إلى 3 فرق على الأقل.', 'At least three teams are needed.'),
  // ---- help
  'too_many_tickets': Bi(
    'لديك طلبات مفتوحة كثيرة. انتظر الرد عليها.',
    'Wait for an answer to your open requests.',
  ),
};
