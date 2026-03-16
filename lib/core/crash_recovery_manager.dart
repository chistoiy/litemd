import 'dart:async';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as path;
import 'package:shared_preferences/shared_preferences.dart';

class CrashRecoveryManager {
  final SharedPreferences prefs;

  CrashRecoveryManager(this.prefs);

  static const String _crashLogDir = 'crash';
  static const String _autoSaveDir = 'auto_save';

  Future<void> saveCrashLog(String error, StackTrace stackTrace) async {
    try {
      final appDir = await getApplicationDocumentsDirectory();
      final crashDir = Directory(
        path.join(appDir.path, '.cache', _crashLogDir),
      );

      if (!await crashDir.exists()) {
        await crashDir.create(recursive: true);
      }

      final timestamp = DateTime.now().toIso8601String();
      final logFile = File(path.join(crashDir.path, 'crash_$timestamp.log'));

      final logContent = '''
崩溃时间: $timestamp
错误信息:
$error

堆栈跟踪:
$stackTrace
''';

      await logFile.writeAsString(logContent);
    } catch (e) {
      print('Failed to save crash log: $e');
    }
  }

  Future<List<File>> getCrashLogs() async {
    try {
      final appDir = await getApplicationDocumentsDirectory();
      final crashDir = Directory(
        path.join(appDir.path, '.cache', _crashLogDir),
      );

      if (!await crashDir.exists()) {
        return [];
      }

      final files = crashDir.listSync().whereType<File>().toList();
      files.sort(
        (a, b) => b.lastModifiedSync().compareTo(a.lastModifiedSync()),
      );

      return files;
    } catch (e) {
      print('Failed to get crash logs: $e');
      return [];
    }
  }

  Future<void> clearCrashLogs() async {
    try {
      final appDir = await getApplicationDocumentsDirectory();
      final crashDir = Directory(
        path.join(appDir.path, '.cache', _crashLogDir),
      );

      if (await crashDir.exists()) {
        await crashDir.delete(recursive: true);
        await crashDir.create(recursive: true);
      }
    } catch (e) {
      print('Failed to clear crash logs: $e');
    }
  }

  Future<bool> recoverFromCrash() async {
    try {
      final crashLogs = await getCrashLogs();

      if (crashLogs.isEmpty) {
        return false;
      }

      return false;
    } catch (e) {
      print('Failed to recover from crash: $e');
      return false;
    }
  }

  Future<void> clearAutoSavedContent() async {
    try {
      final appDir = await getApplicationDocumentsDirectory();
      final autoSaveDir = Directory(
        path.join(appDir.path, '.cache', _autoSaveDir),
      );

      if (await autoSaveDir.exists()) {
        await autoSaveDir.delete(recursive: true);
      }
    } catch (e) {
      print('Failed to clear auto saved content: $e');
    }
  }

  Future<String?> getAutoSavedContent(String fileId) async {
    try {
      final appDir = await getApplicationDocumentsDirectory();
      final autoSaveDir = Directory(
        path.join(appDir.path, '.cache', _autoSaveDir),
      );

      if (!await autoSaveDir.exists()) {
        return null;
      }

      final saveFile = File(path.join(autoSaveDir.path, '$fileId.md'));

      if (!await saveFile.exists()) {
        return null;
      }

      return await saveFile.readAsString();
    } catch (e) {
      print('Failed to get auto saved content: $e');
      return null;
    }
  }

  Future<void> autoSaveContent(String fileId, String content) async {
    try {
      final appDir = await getApplicationDocumentsDirectory();
      final autoSaveDir = Directory(
        path.join(appDir.path, '.cache', _autoSaveDir),
      );

      if (!await autoSaveDir.exists()) {
        await autoSaveDir.create(recursive: true);
      }

      final saveFile = File(path.join(autoSaveDir.path, '$fileId.md'));
      await saveFile.writeAsString(content);
    } catch (e) {
      print('Failed to auto save content: $e');
    }
  }

  Future<void> clearOldAutoSaves({int days = 7}) async {
    try {
      final appDir = await getApplicationDocumentsDirectory();
      final autoSaveDir = Directory(
        path.join(appDir.path, '.cache', _autoSaveDir),
      );

      if (!await autoSaveDir.exists()) {
        return;
      }

      final cutoffTime = DateTime.now().subtract(Duration(days: days));
      var deletedCount = 0;

      for (final file in autoSaveDir.listSync()) {
        if (file is File) {
          final modified = file.lastModifiedSync();
          if (modified.isBefore(cutoffTime)) {
            await file.delete();
            deletedCount++;
          }
        }
      }

      print('Cleared $deletedCount old auto-saved files');
    } catch (e) {
      print('Failed to clear old auto saves: $e');
    }
  }

  Future<int> getCacheSize() async {
    try {
      final appDir = await getApplicationDocumentsDirectory();
      final autoSaveDir = Directory(
        path.join(appDir.path, '.cache', _autoSaveDir),
      );

      if (!await autoSaveDir.exists()) {
        return 0;
      }

      var totalSize = 0;
      for (final file in autoSaveDir.listSync()) {
        if (file is File) {
          totalSize += await file.length();
        }
      }

      return totalSize;
    } catch (e) {
      print('Failed to get cache size: $e');
      return 0;
    }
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
