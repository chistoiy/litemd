import 'dart:convert';
import 'dart:io';
import 'package:archive/archive.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

class BackupService {
  static const String backupFolder = 'backups';
  static const String dataFolder = 'data';
  static const String configFile = 'config.json';
  static const String tagsFile = 'tags.json';

  static Future<String> getBackupDirectory() async {
    final appDocDir = await getApplicationDocumentsDirectory();
    final backupDir = Directory(path.join(appDocDir.path, backupFolder));
    if (!await backupDir.exists()) {
      await backupDir.create(recursive: true);
    }
    return backupDir.path;
  }

  static Future<String> generateBackupFilename() async {
    final now = DateTime.now();
    final timestamp = '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}_${now.hour.toString().padLeft(2, '0')}${now.minute.toString().padLeft(2, '0')}${now.second.toString().padLeft(2, '0')}';
    return 'lightwrite_backup_$timestamp.zip';
  }

  static Future<File> createBackup({
    required List<Directory> sourceDirectories,
    required String configJson,
    required String tagsJson,
    required String backupPath,
  }) async {
    final archive = Archive();

    for (final dir in sourceDirectories) {
      if (!await dir.exists()) continue;
      
      await _addDirectoryToArchive(dir, dir.parent.path, archive);
    }

    final configData = utf8.encode(configJson);
    archive.addFile(ArchiveFile(configFile, configData.length, configData));

    final tagsData = utf8.encode(tagsJson);
    archive.addFile(ArchiveFile(tagsFile, tagsData.length, tagsData));

    final zipData = ZipEncoder().encode(archive);
    final backupFile = File(backupPath);
    await backupFile.writeAsBytes(zipData!);

    return backupFile;
  }

  static Future<void> _addDirectoryToArchive(
    Directory dir,
    String basePath,
    Archive archive,
  ) async {
    final entities = await dir.list().toList();
    
    for (final entity in entities) {
      if (entity is File) {
        final relativePath = path.relative(entity.path, from: basePath);
        final fileData = await entity.readAsBytes();
        archive.addFile(ArchiveFile(
          path.join(dataFolder, relativePath),
          fileData.length,
          fileData,
        ));
      } else if (entity is Directory) {
        await _addDirectoryToArchive(entity, basePath, archive);
      }
    }
  }

  static Future<bool> validateBackup(File backupFile) async {
    try {
      final bytes = await backupFile.readAsBytes();
      final archive = ZipDecoder().decodeBytes(bytes);
      
      bool hasConfig = false;
      bool hasTags = false;
      bool hasData = false;
      
      for (final file in archive) {
        if (file.name == configFile) hasConfig = true;
        if (file.name == tagsFile) hasTags = true;
        if (file.name.startsWith('$dataFolder/')) hasData = true;
      }
      
      return hasConfig && hasTags;
    } catch (e) {
      return false;
    }
  }

  static Future<Map<String, dynamic>> extractBackup(File backupFile) async {
    final bytes = await backupFile.readAsBytes();
    final archive = ZipDecoder().decodeBytes(bytes);
    
    String? configJson;
    String? tagsJson;
    final List<ArchiveFile> dataFiles = [];
    
    for (final file in archive) {
      if (file.name == configFile) {
        configJson = utf8.decode(file.content as List<int>);
      } else if (file.name == tagsFile) {
        tagsJson = utf8.decode(file.content as List<int>);
      } else if (file.name.startsWith('$dataFolder/')) {
        dataFiles.add(file);
      }
    }
    
    return {
      'config': configJson,
      'tags': tagsJson,
      'dataFiles': dataFiles,
    };
  }

  static Future<void> restoreDataFiles(
    List<ArchiveFile> dataFiles,
    String targetPath,
  ) async {
    for (final file in dataFiles) {
      if (!file.isFile) continue;
      
      final relativePath = file.name.substring('$dataFolder/'.length);
      final targetFile = File(path.join(targetPath, relativePath));
      
      await targetFile.parent.create(recursive: true);
      await targetFile.writeAsBytes(file.content as List<int>);
    }
  }

  static Future<List<File>> listBackups() async {
    final backupDirPath = await getBackupDirectory();
    final backupDir = Directory(backupDirPath);
    
    if (!await backupDir.exists()) return [];
    
    final files = await backupDir.list().toList();
    final zipFiles = files
        .whereType<File>()
        .where((file) => file.path.endsWith('.zip'))
        .toList();
    
    zipFiles.sort((a, b) => b.lastModifiedSync().compareTo(a.lastModifiedSync()));
    
    return zipFiles;
  }

  static Future<void> deleteOldBackups(int keepCount) async {
    final backups = await listBackups();
    if (backups.length <= keepCount) return;
    
    for (int i = keepCount; i < backups.length; i++) {
      try {
        await backups[i].delete();
      } catch (e) {
      }
    }
  }
}
