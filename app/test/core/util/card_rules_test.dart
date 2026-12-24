import 'package:ajdabiya_play/core/util/card_rules.dart';
import 'package:flutter_test/flutter_test.dart';

void check(String name, bool ok) => expect(ok, isTrue, reason: name);

void main() {
  group('Card rules', () {
    test('Every rule holds', () {
      check('luhn test card', luhnValid('4242 4242 4242 4242'));
      check('luhn bad', !luhnValid('4242 4242 4242 4241'));
      check('format', formatCardNumber('4242424242424242') == '4242 4242 4242 4242');
      check('format partial', formatCardNumber('42424') == '4242 4');
      check(
        'expiry fmt',
        formatExpiry('1227') == '12/27' && formatExpiry('1') == '1' && formatExpiry('122') == '12/2',
      );
      check('caret end', caretAfterDigits('4242 4', 5) == 6);
      check('caret after group', caretAfterDigits('4242 4242', 4) == 4);
      check('caret start', caretAfterDigits('4242', 0) == 0);
      check('caret beyond', caretAfterDigits('42', 9) == 2);
      check('digits before', digitsBeforeCaret('4242 42', 6) == 5);
      check('digits before neg', digitsBeforeCaret('4242', -1) == 4);
      check('digits before big', digitsBeforeCaret('42', 50) == 2);
      const String typed = '42942 4242';
      final String f = formatCardNumber(typed);
      check('regroup', f == '4294 2424 2');
      final int caret = caretAfterDigits(f, digitsBeforeCaret(typed, 3));
      check('caret mid', caret == 3);
      check('expiry valid', expiryValid('12/27', DateTime(2026, 11, 18)));
      check('expiry past', !expiryValid('10/26', DateTime(2026, 11, 18)));
      check('expiry this month', expiryValid('11/26', DateTime(2026, 11, 18)));
      check('expiry bad month', !expiryValid('13/27', DateTime(2026, 11, 18)));
      check(
        'brand',
        cardBrand('4242') == CardBrand.visa &&
            cardBrand('5555') == CardBrand.mastercard &&
            cardBrand('3782') == CardBrand.other,
      );
    });
  });
}
