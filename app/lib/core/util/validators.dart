// Form validation as plain Dart: functions return a [FieldError] (or null),
// and the screen turns it into a message in the current language.

import 'package:ajdabiya_play/core/util/text_utils.dart';

enum FieldError {
  required,
  invalidEmail,
  invalidPhone,
  shortPassword,
  weakPassword,
  passwordMismatch,
  invalidUsername,
  tooShort,
  invalidCode,
}

final RegExp _email = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$');
final RegExp _username = RegExp(r'^[a-zA-Z][a-zA-Z0-9_.]{2,19}$');

FieldError? validateRequired(String? value) =>
    (value == null || value.trim().isEmpty) ? FieldError.required : null;

FieldError? validateEmail(String? value) {
  final String v = (value ?? '').trim();
  if (v.isEmpty) {
    return FieldError.required;
  }
  return _email.hasMatch(v) ? null : FieldError.invalidEmail;
}

/// A Libyan mobile number: +218 9X XXX XXXX, 09X XXX XXXX or 9X XXX XXXX.
/// Returns the number as `+2189XXXXXXXX`, or null when it is not one.
String? normalizeLibyanPhone(String input) {
  String digits = toWesternDigits(input).replaceAll(RegExp(r'[^0-9+]'), '');
  if (digits.startsWith('+218')) {
    digits = digits.substring(4);
  } else if (digits.startsWith('00218')) {
    digits = digits.substring(5);
  } else if (digits.startsWith('218') && digits.length == 12) {
    digits = digits.substring(3);
  }
  if (digits.startsWith('0')) {
    digits = digits.substring(1);
  }
  if (digits.length == 9 && digits.startsWith('9') && !digits.contains('+')) {
    return '+218$digits';
  }
  return null;
}

FieldError? validatePhone(String? value) {
  final String v = (value ?? '').trim();
  if (v.isEmpty) {
    return FieldError.required;
  }
  return normalizeLibyanPhone(v) == null ? FieldError.invalidPhone : null;
}

/// 0 (empty) … 4 (strong).
int passwordStrength(String password) {
  if (password.isEmpty) {
    return 0;
  }
  int score = 0;
  if (password.length >= 8) {
    score++;
  }
  if (RegExp('[a-z]').hasMatch(password) && RegExp('[A-Z]').hasMatch(password)) {
    score++;
  }
  if (RegExp('[0-9]').hasMatch(password)) {
    score++;
  }
  if (RegExp(r'[^A-Za-z0-9]').hasMatch(password) || password.length >= 12) {
    score++;
  }
  return score;
}

FieldError? validatePassword(String? value) {
  final String v = value ?? '';
  if (v.isEmpty) {
    return FieldError.required;
  }
  if (v.length < 8) {
    return FieldError.shortPassword;
  }
  if (!RegExp('[A-Za-z]').hasMatch(v) || !RegExp('[0-9]').hasMatch(v)) {
    return FieldError.weakPassword;
  }
  return null;
}

FieldError? validateUsername(String? value) {
  final String v = (value ?? '').trim();
  if (v.isEmpty) {
    return FieldError.required;
  }
  return _username.hasMatch(v) ? null : FieldError.invalidUsername;
}

FieldError? validateName(String? value) {
  final String v = (value ?? '').trim();
  if (v.isEmpty) {
    return FieldError.required;
  }
  return v.length < 2 ? FieldError.tooShort : null;
}

FieldError? validateCode(String? value, {int length = 6}) {
  final String v = (value ?? '').trim();
  if (v.isEmpty) {
    return FieldError.required;
  }
  return (v.length == length && int.tryParse(v) != null) ? null : FieldError.invalidCode;
}
