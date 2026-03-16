import 'dart:async';
import 'package:shared_preferences/shared_preferences.dart';

class AutoSaveManager {
  final SharedPreferences prefs;
  Timer? _autoSaveTimer;
  bool _isSaving = false;

  AutoSaveManager(this.prefs);

  bool get isSaving => _isSaving;

  void startAutoSave() {
    stopAutoSave();

    final interval = prefs.getInt('auto_save_interval') ?? 0;
    if (interval <= 0) {
      return;
    }

    final intervalMs = interval * 60 * 1000;
    _autoSaveTimer = Timer.periodic(
      Duration(milliseconds: intervalMs),
      (timer) => _performAutoSave(),
    );
  }

  void stopAutoSave() {
    _autoSaveTimer?.cancel();
    _autoSaveTimer = null;
  }

  Future<void> _performAutoSave() async {
    if (_isSaving) {
      return;
    }

    _isSaving = true;

    try {
      await prefs.setBool('is_saving', false);
    } catch (e) {
      print('Auto save failed: $e');
    } finally {
      _isSaving = false;
    }
  }

  Future<void> triggerManualSave() async {
    await _performAutoSave();
  }

  void updateAutoSaveInterval(int minutes) async {
    await prefs.setInt('auto_save_interval', minutes);
    startAutoSave();
  }

  void dispose() {
    stopAutoSave();
  }
}
