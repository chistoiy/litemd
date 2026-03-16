import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum ThemeModeType { light, dark, system }

class ThemeManager extends ChangeNotifier {
  final SharedPreferences prefs;
  ThemeModeType _themeModeType = ThemeModeType.system;

  ThemeManager(this.prefs) {
    _loadTheme();
  }

  ThemeModeType get themeModeType => _themeModeType;

  ThemeMode get themeMode {
    switch (_themeModeType) {
      case ThemeModeType.light:
        return ThemeMode.light;
      case ThemeModeType.dark:
        return ThemeMode.dark;
      case ThemeModeType.system:
        return ThemeMode.system;
    }
  }

  ThemeData get lightTheme => _buildLightTheme();

  ThemeData get darkTheme => _buildDarkTheme();

  void _loadTheme() {
    final savedTheme = prefs.getString('theme_mode');
    if (savedTheme != null) {
      _themeModeType = ThemeModeType.values.firstWhere(
        (e) => e.toString() == savedTheme,
        orElse: () => ThemeModeType.system,
      );
    }
    notifyListeners();
  }

  Future<void> setThemeMode(ThemeModeType mode) async {
    _themeModeType = mode;
    await prefs.setString('theme_mode', mode.toString());
    notifyListeners();
  }

  ThemeData _buildLightTheme() {
    return ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: Colors.blue,
        brightness: Brightness.light,
      ),
      scaffoldBackgroundColor: Colors.grey[50],
      cardTheme: CardThemeData(
        elevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
      appBarTheme: const AppBarTheme(
        centerTitle: true,
        elevation: 0,
      ),
    );
  }

  ThemeData _buildDarkTheme() {
    return ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: Colors.blue,
        brightness: Brightness.dark,
      ),
      scaffoldBackgroundColor: Colors.grey[900],
      cardTheme: CardThemeData(
        elevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
      appBarTheme: const AppBarTheme(
        centerTitle: true,
        elevation: 0,
      ),
    );
  }
}
