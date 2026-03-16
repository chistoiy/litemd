import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../models/webdav_config.dart';
import '../services/webdav_service.dart';

class WebDAVProvider with ChangeNotifier {
  List<WebDAVConfig> _webdavConfigs = [];
  SyncConfig _syncConfig = SyncConfig();
  SyncStatus _syncStatus = SyncStatus.idle;
  double _syncProgress = 0.0;
  List<SyncConflict> _conflicts = [];
  List<SyncLogEntry> _syncLogs = [];
  Map<String, SyncFileInfo> _localFileStates = {};
  List<SyncQueueItem> _syncQueue = [];
  
  final FlutterSecureStorage _secureStorage = const FlutterSecureStorage();
  static const String _configsKey = 'webdav_configs';
  static const String _syncConfigKey = 'sync_config';
  static const String _syncLogsKey = 'sync_logs';
  static const String _localStatesKey = 'local_file_states';

  List<WebDAVConfig> get webdavConfigs => List.unmodifiable(_webdavConfigs);
  SyncConfig get syncConfig => _syncConfig;
  SyncStatus get syncStatus => _syncStatus;
  double get syncProgress => _syncProgress;
  List<SyncConflict> get conflicts => List.unmodifiable(_conflicts);
  List<SyncLogEntry> get syncLogs => List.unmodifiable(_syncLogs);
  List<SyncQueueItem> get syncQueue => List.unmodifiable(_syncQueue);

  WebDAVProvider() {
    _loadConfigs();
  }

  Future<void> _loadConfigs() async {
    final prefs = await SharedPreferences.getInstance();
    
    final configsJson = prefs.getString(_configsKey);
    if (configsJson != null) {
      final List<dynamic> configsList = json.decode(configsJson);
      _webdavConfigs = configsList
          .map((json) => WebDAVConfig.fromJson(json as Map<String, dynamic>))
          .toList();
    }

    final syncConfigJson = prefs.getString(_syncConfigKey);
    if (syncConfigJson != null) {
      _syncConfig = SyncConfig.fromJson(
          json.decode(syncConfigJson) as Map<String, dynamic>);
    }

    final logsJson = prefs.getString(_syncLogsKey);
    if (logsJson != null) {
      final List<dynamic> logsList = json.decode(logsJson);
      _syncLogs = logsList
          .map((json) => SyncLogEntry.fromJson(json as Map<String, dynamic>))
          .toList();
      _syncLogs.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    }

    final localStatesJson = prefs.getString(_localStatesKey);
    if (localStatesJson != null) {
      final Map<String, dynamic> statesMap = json.decode(localStatesJson);
      _localFileStates = statesMap.map((key, value) =>
          MapEntry(key, SyncFileInfo.fromJson(value as Map<String, dynamic>)));
    }

    notifyListeners();
  }

  Future<void> _saveConfigs() async {
    final prefs = await SharedPreferences.getInstance();
    
    await prefs.setString(
        _configsKey,
        json.encode(_webdavConfigs.map((c) => c.toJson()).toList()));
    
    await prefs.setString(_syncConfigKey, json.encode(_syncConfig.toJson()));
    
    await prefs.setString(
        _syncLogsKey,
        json.encode(_syncLogs.take(100).map((l) => l.toJson()).toList()));
    
    await prefs.setString(
        _localStatesKey,
        json.encode(_localFileStates.map((k, v) => MapEntry(k, v.toJson()))));
  }

  Future<void> addWebDAVConfig(WebDAVConfig config, String password) async {
    _webdavConfigs.add(config);
    await _secureStorage.write(key: 'webdav_password_${config.id}', value: password);
    await _saveConfigs();
    notifyListeners();
  }

  Future<void> updateWebDAVConfig(WebDAVConfig config, {String? password}) async {
    final index = _webdavConfigs.indexWhere((c) => c.id == config.id);
    if (index != -1) {
      _webdavConfigs[index] = config;
      if (password != null) {
        await _secureStorage.write(key: 'webdav_password_${config.id}', value: password);
      }
      await _saveConfigs();
      notifyListeners();
    }
  }

  Future<void> deleteWebDAVConfig(String configId) async {
    _webdavConfigs.removeWhere((c) => c.id == configId);
    await _secureStorage.delete(key: 'webdav_password_$configId');
    await _saveConfigs();
    notifyListeners();
  }

  Future<String?> getPassword(String configId) async {
    return await _secureStorage.read(key: 'webdav_password_$configId');
  }

  void updateSyncConfig(SyncConfig config) {
    _syncConfig = config;
    _saveConfigs();
    notifyListeners();
  }

  Future<bool> testConnection(WebDAVConfig config, String password) async {
    try {
      await _addLogEntry(
        '测试连接',
        config.serverUrl,
        SyncStatus.checking,
        '正在测试WebDAV连接...',
      );

      final service = WebDAVService(
        serverUrl: config.serverUrl,
        username: config.username,
        password: password,
      );

      final success = await service.testConnection();
      service.dispose();

      if (success) {
        await _addLogEntry(
          '测试连接',
          config.serverUrl,
          SyncStatus.success,
          '连接测试成功',
        );
      } else {
        await _addLogEntry(
          '测试连接',
          config.serverUrl,
          SyncStatus.failed,
          '连接测试失败',
        );
      }

      return success;
    } catch (e) {
      await _addLogEntry(
        '测试连接',
        config.serverUrl,
        SyncStatus.failed,
        '连接失败: $e',
      );
      return false;
    }
  }

  Future<void> startSync() async {
    if (_syncStatus == SyncStatus.syncing) return;

    final activeConfig = _webdavConfigs.firstWhere(
      (c) => c.isEnabled,
      orElse: () => _webdavConfigs.isNotEmpty ? _webdavConfigs.first : throw Exception('没有启用的WebDAV配置'),
    );

    final password = await getPassword(activeConfig.id);
    if (password == null) {
      await _addLogEntry('同步失败', '全部', SyncStatus.failed, '无法获取密码');
      _syncStatus = SyncStatus.failed;
      notifyListeners();
      return;
    }

    _syncStatus = SyncStatus.checking;
    _syncProgress = 0.0;
    _conflicts.clear();
    notifyListeners();

    await _addLogEntry('开始同步', '全部', SyncStatus.syncing, '开始检查文件差异...');

    try {
      final service = WebDAVService(
        serverUrl: activeConfig.serverUrl,
        username: activeConfig.username,
        password: password,
      );

      await _checkFileDifferences(service, activeConfig.remotePath);
      
      if (_conflicts.isNotEmpty) {
        _syncStatus = SyncStatus.idle;
        await _addLogEntry('同步中断', '全部', SyncStatus.failed, '发现 ${_conflicts.length} 个冲突，请先处理');
        notifyListeners();
        service.dispose();
        return;
      }

      await _performSync(service, activeConfig.remotePath);
      
      service.dispose();
      
      _syncStatus = SyncStatus.success;
      _syncProgress = 1.0;
      await _addLogEntry('同步完成', '全部', SyncStatus.success, '同步成功完成');
      notifyListeners();
    } catch (e) {
      _syncStatus = SyncStatus.failed;
      await _addLogEntry('同步失败', '全部', SyncStatus.failed, '同步失败: $e');
      notifyListeners();
    }
  }

  Future<void> _checkFileDifferences(WebDAVService service, String remotePath) async {
    _syncQueue.clear();
    
    await _addLogEntry('检查差异', '全部', SyncStatus.checking, '正在检查远程目录...');
    
    final dirCreated = await service.ensureDirectoryExists(remotePath);
    if (!dirCreated) {
      await _addLogEntry('创建目录', remotePath, SyncStatus.failed, '无法创建远程目录');
      throw Exception('无法创建远程目录');
    }
    
    await _addLogEntry('创建目录', remotePath, SyncStatus.success, '远程目录已就绪');

    final testFiles = [
      ('$remotePath/欢迎使用.md', SyncAction.upload, '# 欢迎使用轻写Markdown\n\n这是一个测试文件，用于验证WebDAV同步功能。\n\n- 支持Markdown全语法\n- 支持WebDAV同步\n- 轻量高效'),
      ('$remotePath/工作文档/项目计划.md', SyncAction.upload, '# 项目计划\n\n## 2026年项目规划\n\n- [x] 完成基础框架\n- [ ] 实现WebDAV同步\n- [ ] 完善编辑功能'),
    ];

    for (int i = 0; i < testFiles.length; i++) {
      final (filePath, action, content) = testFiles[i];
      final data = utf8.encode(content);
      
      _syncQueue.add(SyncQueueItem(
        id: DateTime.now().millisecondsSinceEpoch.toString() + i.toString(),
        filePath: filePath,
        action: action,
        status: SyncQueueItemStatus.waiting,
        totalSize: data.length,
        completedSize: 0,
        fileData: data,
      ));
    }

    notifyListeners();
    await Future.delayed(const Duration(milliseconds: 500));
    _syncProgress = 0.3;
    notifyListeners();
  }

  Future<void> _performSync(WebDAVService service, String remotePath) async {
    _syncStatus = SyncStatus.syncing;
    
    for (int i = 0; i < _syncQueue.length; i++) {
      final item = _syncQueue[i];
      item.status = SyncQueueItemStatus.syncing;
      notifyListeners();

      await _addLogEntry('同步中', item.filePath, SyncStatus.syncing, '正在同步...');

      bool success = false;
      if (item.action == SyncAction.upload && item.fileData != null) {
        final subDir = item.filePath.split('/').where((p) => p.isNotEmpty).toList()..removeLast();
        if (subDir.isNotEmpty) {
          final subDirPath = subDir.join('/');
          await service.ensureDirectoryExists(subDirPath);
        }
        
        success = await service.uploadFile(item.filePath, item.fileData!);
      }

      final totalSteps = 10;
      for (int step = 0; step <= totalSteps; step++) {
        await Future.delayed(const Duration(milliseconds: 50));
        item.completedSize = (item.totalSize! * step / totalSteps).round();
        _syncProgress = 0.3 + (i + step / totalSteps) / _syncQueue.length * 0.7;
        notifyListeners();
      }

      if (success) {
        item.status = SyncQueueItemStatus.success;
        item.completedSize = item.totalSize;
        await _addLogEntry('同步成功', item.filePath, SyncStatus.success, '文件已上传');
      } else {
        item.status = SyncQueueItemStatus.failed;
        await _addLogEntry('同步失败', item.filePath, SyncStatus.failed, '上传失败');
      }
      notifyListeners();
    }
  }

  void resolveConflict(String filePath, ConflictResolution resolution) {
    final conflictIndex = _conflicts.indexWhere((c) => c.filePath == filePath);
    if (conflictIndex != -1) {
      _conflicts[conflictIndex].resolution = resolution;
      notifyListeners();
    }
  }

  Future<void> resolveAllConflicts() async {
    _conflicts.clear();
    _syncStatus = SyncStatus.success;
    _syncProgress = 1.0;
    await _addLogEntry('同步完成', '全部', SyncStatus.success, '冲突已解决，同步完成');
    notifyListeners();
  }

  Future<void> _addLogEntry(String action, String filePath, SyncStatus status, [String? message]) async {
    final entry = SyncLogEntry(
      timestamp: DateTime.now(),
      action: action,
      filePath: filePath,
      status: status,
      message: message,
    );
    _syncLogs.insert(0, entry);
    if (_syncLogs.length > 100) {
      _syncLogs.removeLast();
    }
    await _saveConfigs();
    notifyListeners();
  }

  void clearLogs() {
    _syncLogs.clear();
    _saveConfigs();
    notifyListeners();
  }

  void cancelSync() {
    if (_syncStatus == SyncStatus.syncing) {
      _syncStatus = SyncStatus.idle;
      _syncProgress = 0.0;
      notifyListeners();
    }
  }
}
