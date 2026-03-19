import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SettingsProvider extends ChangeNotifier {
  final SharedPreferences prefs;

  SettingsProvider(this.prefs);

  bool get autoSave => prefs.getBool('auto_save') ?? false;
  int get autoSaveInterval => prefs.getInt('auto_save_interval') ?? 0;

  bool get showLineNumbers => prefs.getBool('show_line_numbers') ?? true;
  bool get enableSyntaxHighlight => prefs.getBool('enable_syntax_highlight') ?? true;
  bool get enableAutoComplete => prefs.getBool('enable_auto_complete') ?? true;

  double get fontSize => prefs.getDouble('font_size') ?? 14.0;
  String get fontFamily => prefs.getString('font_family') ?? 'monospace';

  bool get enableWebDAV => prefs.getBool('enable_webdav') ?? false;
  String? get webDAVUrl => prefs.getString('webdav_url');
  String? get webDAVUsername => prefs.getString('webdav_username');
  String? get webDAVPassword => prefs.getString('webdav_password');

  String get defaultFileExtension => prefs.getString('default_file_extension') ?? 'md';

  bool get restoreTabsOnStartup => prefs.getBool('restore_tabs_on_startup') ?? true;

  int get recentFilesLimit => prefs.getInt('recent_files_limit') ?? 30;

  int get recycleBinAutoCleanDays => prefs.getInt('recycle_bin_auto_clean_days') ?? 0;

  bool get saveBeforeDiff => prefs.getBool('save_before_diff') ?? false;
  int get drawerEdgeDragWidthPercent => prefs.getInt('drawer_edge_drag_width_percent') ?? 50;

  Future<void> setAutoSave(bool value) async {
    await prefs.setBool('auto_save', value);
    notifyListeners();
  }

  Future<void> setAutoSaveInterval(int minutes) async {
    await prefs.setInt('auto_save_interval', minutes);
    notifyListeners();
  }

  Future<void> setShowLineNumbers(bool value) async {
    await prefs.setBool('show_line_numbers', value);
    notifyListeners();
  }

  Future<void> setEnableSyntaxHighlight(bool value) async {
    await prefs.setBool('enable_syntax_highlight', value);
    notifyListeners();
  }

  Future<void> setEnableAutoComplete(bool value) async {
    await prefs.setBool('enable_auto_complete', value);
    notifyListeners();
  }

  Future<void> setFontSize(double size) async {
    await prefs.setDouble('font_size', size);
    notifyListeners();
  }

  Future<void> setFontFamily(String family) async {
    await prefs.setString('font_family', family);
    notifyListeners();
  }

  Future<void> setEnableWebDAV(bool value) async {
    await prefs.setBool('enable_webdav', value);
    notifyListeners();
  }

  Future<void> setWebDAVConfig({
    required String url,
    required String username,
    required String password,
  }) async {
    await prefs.setString('webdav_url', url);
    await prefs.setString('webdav_username', username);
    await prefs.setString('webdav_password', password);
    notifyListeners();
  }

  Future<void> clearWebDAVConfig() async {
    await prefs.remove('webdav_url');
    await prefs.remove('webdav_username');
    await prefs.remove('webdav_password');
    notifyListeners();
  }

  Future<void> setDefaultFileExtension(String extension) async {
    await prefs.setString('default_file_extension', extension);
    notifyListeners();
  }

  Future<void> setRestoreTabsOnStartup(bool value) async {
    await prefs.setBool('restore_tabs_on_startup', value);
    notifyListeners();
  }

  Future<void> setRecentFilesLimit(int limit) async {
    await prefs.setInt('recent_files_limit', limit);
    notifyListeners();
  }

  Future<void> setRecycleBinAutoCleanDays(int days) async {
    await prefs.setInt('recycle_bin_auto_clean_days', days);
    notifyListeners();
  }

  Future<void> setSaveBeforeDiff(bool value) async {
    await prefs.setBool('save_before_diff', value);
    notifyListeners();
  }

  Future<void> setDrawerEdgeDragWidthPercent(int percent) async {
    await prefs.setInt('drawer_edge_drag_width_percent', percent);
    notifyListeners();
  }

  Map<String, dynamic> toJson() {
    return {
      'auto_save': autoSave,
      'auto_save_interval': autoSaveInterval,
      'show_line_numbers': showLineNumbers,
      'enable_syntax_highlight': enableSyntaxHighlight,
      'enable_auto_complete': enableAutoComplete,
      'font_size': fontSize,
      'font_family': fontFamily,
      'enable_webdav': enableWebDAV,
      'webdav_url': webDAVUrl,
      'webdav_username': webDAVUsername,
      'webdav_password': webDAVPassword,
      'default_file_extension': defaultFileExtension,
      'restore_tabs_on_startup': restoreTabsOnStartup,
      'recent_files_limit': recentFilesLimit,
      'recycle_bin_auto_clean_days': recycleBinAutoCleanDays,
      'save_before_diff': saveBeforeDiff,
      'drawer_edge_drag_width_percent': drawerEdgeDragWidthPercent,
    };
  }

  Future<void> fromJson(Map<String, dynamic> json) async {
    if (json.containsKey('auto_save')) {
      await prefs.setBool('auto_save', json['auto_save'] as bool);
    }
    if (json.containsKey('auto_save_interval')) {
      await prefs.setInt('auto_save_interval', json['auto_save_interval'] as int);
    }
    if (json.containsKey('show_line_numbers')) {
      await prefs.setBool('show_line_numbers', json['show_line_numbers'] as bool);
    }
    if (json.containsKey('enable_syntax_highlight')) {
      await prefs.setBool('enable_syntax_highlight', json['enable_syntax_highlight'] as bool);
    }
    if (json.containsKey('enable_auto_complete')) {
      await prefs.setBool('enable_auto_complete', json['enable_auto_complete'] as bool);
    }
    if (json.containsKey('font_size')) {
      await prefs.setDouble('font_size', (json['font_size'] as num).toDouble());
    }
    if (json.containsKey('font_family')) {
      await prefs.setString('font_family', json['font_family'] as String);
    }
    if (json.containsKey('enable_webdav')) {
      await prefs.setBool('enable_webdav', json['enable_webdav'] as bool);
    }
    if (json.containsKey('webdav_url')) {
      final value = json['webdav_url'] as String?;
      if (value != null) {
        await prefs.setString('webdav_url', value);
      } else {
        await prefs.remove('webdav_url');
      }
    }
    if (json.containsKey('webdav_username')) {
      final value = json['webdav_username'] as String?;
      if (value != null) {
        await prefs.setString('webdav_username', value);
      } else {
        await prefs.remove('webdav_username');
      }
    }
    if (json.containsKey('webdav_password')) {
      final value = json['webdav_password'] as String?;
      if (value != null) {
        await prefs.setString('webdav_password', value);
      } else {
        await prefs.remove('webdav_password');
      }
    }
    if (json.containsKey('default_file_extension')) {
      await prefs.setString('default_file_extension', json['default_file_extension'] as String);
    }
    if (json.containsKey('restore_tabs_on_startup')) {
      await prefs.setBool('restore_tabs_on_startup', json['restore_tabs_on_startup'] as bool);
    }
    if (json.containsKey('recent_files_limit')) {
      await prefs.setInt('recent_files_limit', json['recent_files_limit'] as int);
    }
    if (json.containsKey('recycle_bin_auto_clean_days')) {
      await prefs.setInt('recycle_bin_auto_clean_days', json['recycle_bin_auto_clean_days'] as int);
    }
    if (json.containsKey('save_before_diff')) {
      await prefs.setBool('save_before_diff', json['save_before_diff'] as bool);
    }
    if (json.containsKey('drawer_edge_drag_width_percent')) {
      await prefs.setInt('drawer_edge_drag_width_percent', json['drawer_edge_drag_width_percent'] as int);
    }
    notifyListeners();
  }
}
