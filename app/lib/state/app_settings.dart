import 'dart:async';

import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// What the person chose for this phone: colors and language. Privacy and
/// alert settings belong to the account and live on the server
/// (`AuthController.settings`).
class AppSettings extends ChangeNotifier {
  static const String _theme = 'theme';
  static const String _language = 'language';

  SharedPreferences? _store;

  ThemeMode themeMode = ThemeMode.dark;
  Locale locale = const Locale('ar');

  void load(SharedPreferences store) {
    _store = store;
    final String theme = store.getString(_theme) ?? '';
    themeMode = ThemeMode.values.firstWhere((ThemeMode m) => m.name == theme, orElse: () => ThemeMode.dark);
    locale = Locale(store.getString(_language) == 'en' ? 'en' : 'ar');
    notifyListeners();
  }

  void setTheme(ThemeMode mode) {
    themeMode = mode;
    unawaited(_store?.setString(_theme, mode.name));
    notifyListeners();
  }

  void setLanguage(String code) {
    locale = Locale(code);
    unawaited(_store?.setString(_language, code));
    notifyListeners();
  }
}
