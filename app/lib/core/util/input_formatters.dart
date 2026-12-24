import 'package:ajdabiya_play/core/util/card_rules.dart';
import 'package:flutter/services.dart'
    show FilteringTextInputFormatter, TextEditingValue, TextInputFormatter, TextSelection;

/// Turns Arabic-Indic digits (٠-٩) into 0-9 as they are typed, so a phone
/// number or a code typed on an Arabic keyboard still counts as a number.
class WesternDigitsFormatter extends TextInputFormatter {
  const WesternDigitsFormatter();

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final StringBuffer out = StringBuffer();
    for (final int c in newValue.text.runes) {
      if (c >= 0x0660 && c <= 0x0669) {
        out.writeCharCode(0x30 + (c - 0x0660));
      } else if (c >= 0x06F0 && c <= 0x06F9) {
        out.writeCharCode(0x30 + (c - 0x06F0));
      } else {
        out.writeCharCode(c);
      }
    }
    final String text = out.toString();
    return text == newValue.text ? newValue : newValue.copyWith(text: text);
  }
}

/// What a phone field accepts: digits, spaces and a leading plus.
final List<TextInputFormatter> phoneFormatters = <TextInputFormatter>[
  const WesternDigitsFormatter(),
  FilteringTextInputFormatter.allow(RegExp(r'[0-9+\s]')),
];

TextEditingValue _regroup(TextEditingValue value, String Function(String) format) {
  final String text = format(value.text);
  final int digits = digitsBeforeCaret(value.text, value.selection.baseOffset);
  return TextEditingValue(
    text: text,
    selection: TextSelection.collapsed(offset: caretAfterDigits(text, digits)),
  );
}

/// Types a card number as "4242 4242 4242 4242".
class CardNumberFormatter extends TextInputFormatter {
  const CardNumberFormatter();

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) =>
      _regroup(newValue, formatCardNumber);
}

/// Types an expiry date as "MM/YY".
class ExpiryFormatter extends TextInputFormatter {
  const ExpiryFormatter();

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    // Deleting the slash with backspace should delete the digit before it.
    if (oldValue.text.endsWith('/') && newValue.text.length == oldValue.text.length - 1) {
      final String d = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
      final String text = d.isEmpty ? '' : d.substring(0, d.length - 1);
      return TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );
    }
    return _regroup(newValue, formatExpiry);
  }
}
