import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'core/app_config.dart';
import 'core/theme_manager.dart';
import 'providers/app_provider.dart';
import 'providers/file_provider.dart';
import 'providers/tab_provider.dart';
import 'providers/settings_provider.dart';
import 'providers/webdav_provider.dart';
import 'screens/splash_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  
  final appProvider = AppProvider();
  appProvider.initializeManagers(prefs);
  
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => appProvider),
        ChangeNotifierProvider(create: (_) => SettingsProvider(prefs)),
        ChangeNotifierProvider(create: (_) => FileProvider(prefs)),
        ChangeNotifierProvider(create: (_) => TabProvider(prefs)),
        ChangeNotifierProvider(create: (_) => ThemeManager(prefs)),
        ChangeNotifierProvider(create: (_) => WebDAVProvider()),
      ],
      child: const LiteMDApp(),
    ),
  );
}

class LiteMDApp extends StatelessWidget {
  const LiteMDApp({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<ThemeManager>(
      builder: (context, themeManager, child) {
        return MaterialApp(
          title: AppConfig.appName,
          debugShowCheckedModeBanner: false,
          theme: themeManager.lightTheme,
          darkTheme: themeManager.darkTheme,
          themeMode: themeManager.themeMode,
          home: const SplashScreen(),
        );
      },
    );
  }
}
