import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppStateNotifier extends ChangeNotifier {
  final ThemeMode _themeMode = ThemeMode.system;
  Locale _locale = const Locale('en');
  bool _dailyReminders = true;

  ThemeMode get themeMode => ThemeMode.dark;
  Locale get locale => _locale;
  bool get dailyReminders => _dailyReminders;

  AppStateNotifier() {
    _loadSettings();
  }

  void setLocale(Locale newLocale) {
    if (['en', 'id'].contains(newLocale.languageCode)) {
      _locale = newLocale;
      _saveLocale(newLocale.languageCode);
      notifyListeners();
    }
  }

  void setDailyReminders(bool value) {
    _dailyReminders = value;
    _saveDailyReminders(value);
    notifyListeners();
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();

    final langCode = prefs.getString('languageCode');
    if (langCode != null && ['en', 'id'].contains(langCode)) {
      _locale = Locale(langCode);
    } else {
      // Fallback to system locale
      final systemLocale = WidgetsBinding.instance.platformDispatcher.locale.languageCode;
      if (['en', 'id'].contains(systemLocale)) {
        _locale = Locale(systemLocale);
      } else {
        _locale = const Locale('id'); // Default to Indonesian for this app
      }
    }

    _dailyReminders = prefs.getBool('dailyReminders') ?? true;
    notifyListeners();
  }

  Future<void> _saveTheme(bool isDark) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('isDarkTheme', isDark);
  }

  Future<void> _saveLocale(String code) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('languageCode', code);
  }

  Future<void> _saveDailyReminders(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('dailyReminders', value);
  }
}

// Global provider for App Theme & Locale Settings
final appStateProvider = ChangeNotifierProvider<AppStateNotifier>((ref) {
  return AppStateNotifier();
});
