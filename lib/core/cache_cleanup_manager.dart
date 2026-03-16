import 'package:shared_preferences/shared_preferences.dart';

class CacheCleanupManager {
  final SharedPreferences prefs;

  CacheCleanupManager(this.prefs);

  Future<void> performCleanup() async {
    await prefs.remove('temp_data');
  }

  Future<int> getCacheSize() async {
    return 0;
  }

  String formatFileSize(int bytes) {
    if (bytes < 1024) {
      return '$bytes B';
    } else if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(2)} KB';
    } else if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
    } else {
      return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
    }
  }
}
