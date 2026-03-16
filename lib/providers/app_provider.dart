import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/crash_recovery_manager.dart';
import '../core/auto_save_manager.dart';
import '../core/cache_cleanup_manager.dart';

class AppProvider extends ChangeNotifier {
  bool _isInitialized = false;
  bool _hasCrashRecovery = false;
  int _cacheSize = 0;
  bool _isAutoSaving = false;
  bool _isPermissionGranted = false;

  bool get isInitialized => _isInitialized;
  bool get hasCrashRecovery => _hasCrashRecovery;
  int get cacheSize => _cacheSize;
  bool get isAutoSaving => _isAutoSaving;
  bool get isPermissionGranted => _isPermissionGranted;

  CrashRecoveryManager? _crashRecoveryManager;
  AutoSaveManager? _autoSaveManager;
  CacheCleanupManager? _cacheCleanupManager;

  void initializeManagers(SharedPreferences prefs) {
    _crashRecoveryManager = CrashRecoveryManager(prefs);
    _autoSaveManager = AutoSaveManager(prefs);
    _cacheCleanupManager = CacheCleanupManager(prefs);
  }

  Future<void> initialize() async {
    await Future.delayed(const Duration(milliseconds: 500));
    _isInitialized = true;
    notifyListeners();
  }

  Future<void> checkCrashRecovery() async {
    if (_crashRecoveryManager != null) {
      final crashLogs = await _crashRecoveryManager!.getCrashLogs();
      _hasCrashRecovery = crashLogs.isNotEmpty;
      notifyListeners();
    }
  }

  Future<bool> recoverFromCrash() async {
    if (_crashRecoveryManager != null) {
      final success = await _crashRecoveryManager!.recoverFromCrash();
      if (success) {
        _hasCrashRecovery = false;
      }
      notifyListeners();
      return success;
    }
    return false;
  }

  Future<void> dismissCrashRecovery() async {
    _hasCrashRecovery = false;
    notifyListeners();
  }

  Future<void> updateCacheSize() async {
    if (_crashRecoveryManager != null) {
      _cacheSize = await _crashRecoveryManager!.getCacheSize();
      notifyListeners();
    }
  }

  Future<void> clearCache() async {
    if (_cacheCleanupManager != null) {
      await _cacheCleanupManager!.performCleanup();
      if (_crashRecoveryManager != null) {
        await _crashRecoveryManager!.clearAutoSavedContent();
      }
      await updateCacheSize();
    }
  }

  void setAutoSaving(bool value) {
    _isAutoSaving = value;
    notifyListeners();
  }

  void setPermissionGranted(bool value) {
    _isPermissionGranted = value;
    notifyListeners();
  }

  void startAutoSave() {
    _autoSaveManager?.startAutoSave();
  }

  void stopAutoSave() {
    _autoSaveManager?.stopAutoSave();
  }

  CrashRecoveryManager? get crashRecoveryManager => _crashRecoveryManager;
  AutoSaveManager? get autoSaveManager => _autoSaveManager;
  CacheCleanupManager? get cacheCleanupManager => _cacheCleanupManager;
}
