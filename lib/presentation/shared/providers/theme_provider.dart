import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pabili/data/local/prefs/preferences_service.dart';
import 'package:pabili/presentation/design_system/themes/app_theme.dart';

class ThemeNotifier extends StateNotifier<AppTheme> {
  final PreferencesService _prefs;

  ThemeNotifier(this._prefs) : super(_loadTheme(_prefs));

  static AppTheme _loadTheme(PreferencesService prefs) {
    return prefs.darkMode ? AppTheme.dark : AppTheme.light;
  }

  void toggleTheme() {
    final newTheme = state == AppTheme.light ? AppTheme.dark : AppTheme.light;
    state = newTheme;
    _prefs.setDarkMode(newTheme == AppTheme.dark);
  }

  void setTheme(AppTheme theme) {
    state = theme;
    _prefs.setDarkMode(theme == AppTheme.dark);
  }
}